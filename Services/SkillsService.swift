import Foundation
import Observation

@MainActor
@Observable
class SkillsService {
    var installedSkills: [InstalledSkill] = []
    var isLoadingInstalled = false
    var installationStatus: [String: InstallState] = [:]
    var uninstallingSkills: Set<String> = []

    enum InstallState {
        case installing, installed, failed(String)
    }

    private let shell = ShellService()

    // MARK: - Public API

    // MARK: - Shell Escaping

    private static func shellEscape(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    // MARK: - Public API

    func findSkills(query: String) async throws -> [Skill] {
        let output = try await shell.run("npx --yes skills find \(Self.shellEscape(query)) 2>&1")
        let skills = parseSkills(output)
        return await enrichDescriptions(skills)
    }

    /// Sucht parallel nach Skills, Agents und Plugins passend zu den angegebenen Tech-Stacks.
    /// Dedupliziert nach packageId und gruppiert nach `predictedKind`.
    func discoverSkills(for techStacks: [TechStack]) async -> [SkillKind: [Skill]] {
        let base = techStacks.map(\.searchQuery).joined(separator: " ")
        guard !base.isEmpty else { return [:] }

        async let baseSearch   = findSkills(query: base)
        async let agentSearch  = findSkills(query: "\(base) agent")
        async let pluginSearch = findSkills(query: "\(base) plugin")

        let all = ((try? await baseSearch)   ?? [])
                + ((try? await agentSearch)  ?? [])
                + ((try? await pluginSearch) ?? [])

        var seen = Set<String>()
        let unique = all.filter { seen.insert($0.packageId).inserted }
        let sorted = unique.sorted { $0.installCount > $1.installCount }

        return Dictionary(grouping: sorted, by: \.predictedKind)
    }

    enum InstallScope {
        case global
        case project(path: String, name: String)
    }

    func install(_ skill: Skill, scope: InstallScope = .global) async {
        installationStatus[skill.packageId] = .installing
        do {
            let cmd: String
            switch scope {
            case .global:
                cmd = "npx --yes skills add \(Self.shellEscape(skill.packageId)) -g -y 2>&1"
            case .project(let path, _):
                cmd = "cd \(Self.shellEscape(path)) && npx --yes skills add \(Self.shellEscape(skill.packageId)) -y 2>&1"
            }
            _ = try await shell.run(cmd)
            installationStatus[skill.packageId] = .installed
            await loadInstalled()
        } catch {
            installationStatus[skill.packageId] = .failed(error.localizedDescription)
        }
    }

    func loadInstalled() async {
        isLoadingInstalled = true
        defer { isLoadingInstalled = false }
        async let npxTask    = loadInstalledNpx()
        async let pluginTask = loadInstalledPlugins()
        let (npx, plugins) = await (npxTask, pluginTask)
        installedSkills = npx + plugins
    }

    private func loadInstalledNpx() async -> [InstalledSkill] {
        guard let output = try? await shell.run("npx --yes skills list -g 2>&1") else { return [] }
        let parsed = parseInstalled(output)
        let urlMap = readSkillLock()
        return parsed.map { skill in
            InstalledSkill(
                category: skill.category,
                name: skill.name,
                path: skill.path,
                agents: skill.agents,
                description: readSkillDescription(from: skill.path),
                url: urlMap[skill.name] ?? "",
                source: .npx
            )
        }
    }

    private func loadInstalledPlugins() async -> [InstalledSkill] {
        guard let output = try? await shell.run("claude plugins list 2>&1") else { return [] }
        return parsePlugins(output)
    }

    func uninstall(_ skill: InstalledSkill) async {
        uninstallingSkills.insert(skill.name)
        defer { uninstallingSkills.remove(skill.name) }
        _ = try? await shell.run("npx --yes skills remove \(Self.shellEscape(skill.name)) -g -y 2>&1")
        await loadInstalled()
    }

    func isInstalled(_ skill: Skill) -> Bool {
        if case .installed = installationStatus[skill.id] { return true }
        return installedSkills.contains { $0.name == skill.name }
    }

    // MARK: - Parsing

    private func stripANSI(_ s: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: "\\x1b(?:[@-Z\\\\-_]|\\[[0-?]*[ -/]*[@-~])"
        ) else { return s }
        let range = NSRange(s.startIndex..., in: s)
        return regex.stringByReplacingMatches(in: s, range: range, withTemplate: "")
    }

    private func parseSkills(_ raw: String) -> [Skill] {
        let lines = stripANSI(raw)
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }

        var skills: [Skill] = []
        var i = 0

        while i < lines.count {
            let line = lines[i]

            // Package lines look like: owner/repo@skill-name 2.9K installs
            guard line.contains("@"),
                  line.contains("/"),
                  !line.hasPrefix("Install"),
                  !line.hasPrefix("└"),
                  !line.hasPrefix("npx"),
                  !line.isEmpty
            else { i += 1; continue }

            let parts = line.components(separatedBy: " ")
            guard let packageId = parts.first, packageId.contains("@") else { i += 1; continue }

            let installs: String? = parts.count >= 2 && parts[1] != "installs" ? parts[1] : nil

            // Collect optional description and URL from following lines
            var description = ""
            var url = ""
            var j = i + 1
            while j < lines.count {
                let next = lines[j]
                if next.isEmpty { break }
                if next.hasPrefix("└") {
                    url = next
                        .replacingOccurrences(of: "└", with: "")
                        .trimmingCharacters(in: .whitespaces)
                    j += 1
                    break
                }
                // Any other non-empty line before └ is treated as description
                if description.isEmpty {
                    description = next
                }
                j += 1
            }
            i = j

            let name = packageId.components(separatedBy: "@").last ?? packageId
            skills.append(Skill(name: name, packageId: packageId, installs: installs, url: url, description: description))
        }

        return skills
    }

    // MARK: - Description Enrichment

    /// Lädt Beschreibungen von GitHub für Skills ohne bekannte statische Beschreibung.
    /// Versucht zuerst die URL aus dem CLI-Output, fällt dann auf packageId-basierte GitHub-Suche zurück.
    private func enrichDescriptions(_ skills: [Skill]) async -> [Skill] {
        let needsEnrichment = skills.filter { $0.effectiveDescription.isEmpty }
        guard !needsEnrichment.isEmpty else { return skills }

        let fetched: [(String, String)] = await withTaskGroup(of: (String, String).self) { group in
            for skill in needsEnrichment {
                let packageId = skill.packageId
                let url = skill.url
                group.addTask {
                    var desc = ""
                    if !url.isEmpty { desc = await self.fetchDescriptionFromURL(url) }
                    if desc.isEmpty  { desc = await self.fetchDescriptionFromPackageId(packageId) }
                    return (packageId, desc)
                }
            }
            var results: [(String, String)] = []
            for await pair in group { results.append(pair) }
            return results
        }

        let descriptionMap = Dictionary(uniqueKeysWithValues: fetched.filter { !$0.1.isEmpty })
        return skills.map { skill in
            guard let desc = descriptionMap[skill.packageId] else { return skill }
            return Skill(name: skill.name, packageId: skill.packageId,
                         installs: skill.installs, url: skill.url, description: desc)
        }
    }

    // MARK: - URL-basierte Skill-Erkennung

    /// Versucht aus einer URL einen `Skill` zu erzeugen.
    /// Unterstützt GitHub-SKILL.md-Links und GitHub-Repo-URLs.
    /// Gibt `nil` zurück wenn die URL nicht als Skill erkannt werden kann.
    func fetchSkill(from urlString: String) async -> Skill? {
        guard urlString.hasPrefix("https://github.com/") ||
              urlString.hasPrefix("http://github.com/") else { return nil }

        let normalized = urlString.replacingOccurrences(of: "http://", with: "https://")
        let withoutBase = normalized.replacingOccurrences(of: "https://github.com/", with: "")
        let parts = withoutBase.components(separatedBy: "/").filter { !$0.isEmpty }
        guard parts.count >= 2 else { return nil }

        let owner = parts[0]
        let repo  = parts[1]

        // Direktlink auf eine .md-Datei: skills/skill-name.md oder beliebiger Pfad
        if normalized.hasSuffix(".md"), let fileName = parts.last {
            let skillName  = String(fileName.dropLast(3))  // .md entfernen
            let packageId  = "\(owner)/\(repo)@\(skillName)"
            let description = await fetchDescriptionFromURL(normalized)
            return Skill(name: skillName, packageId: packageId,
                         installs: nil, url: normalized, description: description)
        }

        // Repo-URL: bekannte Skill-Dateipfade auf main und master ausprobieren
        let candidates = ["SKILL.md", "skill.md", "\(repo).md", "skills/\(repo).md"]
        for branch in ["main", "master"] {
            for candidate in candidates {
                let rawURLString = "https://raw.githubusercontent.com/\(owner)/\(repo)/\(branch)/\(candidate)"
                guard let url = URL(string: rawURLString),
                      let (data, response) = try? await URLSession.shared.data(from: url),
                      (response as? HTTPURLResponse)?.statusCode == 200,
                      let content = String(data: data, encoding: .utf8),
                      !content.hasPrefix("<!DOCTYPE"),
                      !content.hasPrefix("<html") else { continue }

                let description = extractDescriptionFromMarkdown(content)
                return Skill(name: repo,
                             packageId: "\(owner)/\(repo)",
                             installs: nil,
                             url: "https://github.com/\(owner)/\(repo)",
                             description: description)
            }
        }

        // Letzter Fallback: Netz-Suche mit dem Repo-Namen
        return (try? await findSkills(query: repo))?.first
    }

    /// Lädt den Rohinhalt einer GitHub-URL und extrahiert die Skill-Beschreibung.
    /// Nur GitHub-Blob-URLs werden verarbeitet — andere URLs und HTML-Antworten werden ignoriert.
    private func fetchDescriptionFromURL(_ urlString: String) async -> String {
        guard urlString.hasPrefix("https://github.com/"),
              urlString.contains("/blob/") else { return "" }

        let rawURL = urlString
            .replacingOccurrences(of: "https://github.com/", with: "https://raw.githubusercontent.com/")
            .replacingOccurrences(of: "/blob/", with: "/")
        guard let url = URL(string: rawURL) else { return "" }
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let content = String(data: data, encoding: .utf8),
              !content.hasPrefix("<!DOCTYPE"),
              !content.hasPrefix("<html") else { return "" }
        return extractDescriptionFromMarkdown(content)
    }

    /// Versucht aus einem packageId (`owner/repo@skill-name`) eine Beschreibung von GitHub zu laden.
    /// Probiert typische Dateipfade auf main und master branch.
    private func fetchDescriptionFromPackageId(_ packageId: String) async -> String {
        let atSplit = packageId.components(separatedBy: "@")
        guard let repoPart = atSplit.first, repoPart.contains("/") else { return "" }
        let repoParts = repoPart.components(separatedBy: "/")
        guard repoParts.count >= 2 else { return "" }
        let owner     = repoParts[0]
        let repo      = repoParts[1]
        let skillName = atSplit.count > 1 ? atSplit[1] : repo

        let candidates = ["SKILL.md", "skill.md", "\(skillName).md", "skills/\(skillName).md", "\(repo).md"]
        for branch in ["main", "master"] {
            for candidate in candidates {
                let rawURL = "https://raw.githubusercontent.com/\(owner)/\(repo)/\(branch)/\(candidate)"
                guard let url = URL(string: rawURL),
                      let (data, response) = try? await URLSession.shared.data(from: url),
                      (response as? HTTPURLResponse)?.statusCode == 200,
                      let content = String(data: data, encoding: .utf8),
                      !content.hasPrefix("<!DOCTYPE"),
                      !content.hasPrefix("<html") else { continue }
                let desc = extractDescriptionFromMarkdown(content)
                if !desc.isEmpty { return desc }
            }
        }
        return ""
    }

    /// Extrahiert `description:` aus YAML-Frontmatter oder fällt auf die erste Inhaltszeile zurück.
    private func extractDescriptionFromMarkdown(_ content: String) -> String {
        let lines = content.components(separatedBy: "\n")
        if lines.first?.trimmingCharacters(in: .whitespaces) == "---" {
            var inFrontmatter = true
            for line in lines.dropFirst() {
                let t = line.trimmingCharacters(in: .whitespaces)
                if t == "---" { inFrontmatter = false; continue }
                if inFrontmatter, t.hasPrefix("description:") {
                    return String(t.dropFirst("description:".count))
                        .trimmingCharacters(in: .whitespaces)
                        .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                }
            }
        }
        for line in lines {
            let t = line.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty, !t.hasPrefix("#"), !t.hasPrefix("---"), !t.hasPrefix(">") else { continue }
            return String(t.prefix(160))
        }
        return ""
    }

    /// Liest die Kurzbeschreibung eines Skills aus seiner SKILL.md-Datei.
    private func readSkillDescription(from path: String) -> String {
        let expanded = path.replacingOccurrences(of: "~", with: NSHomeDirectory())
        let candidates = [expanded, "\(expanded)/SKILL.md", "\(expanded)/skill.md"]
        guard let content = candidates.compactMap({ try? String(contentsOfFile: $0, encoding: .utf8) }).first
        else { return "" }
        return extractDescriptionFromMarkdown(content)
    }

    /// Liest ~/.agents/.skill-lock.json und gibt eine Map skill-name → GitHub-URL zurück.
    private func readSkillLock() -> [String: String] {
        let lockPath = NSHomeDirectory() + "/.agents/.skill-lock.json"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: lockPath)),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let skills = json["skills"] as? [String: Any] else { return [:] }
        var result: [String: String] = [:]
        for (name, value) in skills {
            if let skill = value as? [String: Any],
               let sourceUrl = skill["sourceUrl"] as? String {
                result[name] = sourceUrl.replacingOccurrences(of: ".git", with: "")
            }
        }
        return result
    }

    /// Parst die Ausgabe von `claude plugins list`.
    /// Erwartet Zeilen der Form `❯ name@registry` mit optionalen Folgezeilen `Version: x`, `Scope: y`.
    private func parsePlugins(_ raw: String) -> [InstalledSkill] {
        let lines = stripANSI(raw).components(separatedBy: "\n")
        var result: [InstalledSkill] = []
        var i = 0

        while i < lines.count {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)

            guard trimmed.hasPrefix("❯") else { i += 1; continue }

            let nameRaw = String(trimmed.dropFirst())
                .trimmingCharacters(in: .whitespaces)
            let name = nameRaw.components(separatedBy: "@").first
                .map { $0.trimmingCharacters(in: .whitespaces) } ?? nameRaw

            guard !name.isEmpty else { i += 1; continue }

            var version = ""
            var scope   = "User"

            var j = i + 1
            while j < lines.count {
                let next = lines[j].trimmingCharacters(in: .whitespaces)
                guard !next.isEmpty && !next.hasPrefix("❯") else { break }
                if next.lowercased().hasPrefix("version:") {
                    version = String(next.dropFirst("version:".count))
                        .trimmingCharacters(in: .whitespaces)
                } else if next.lowercased().hasPrefix("scope:") {
                    scope = String(next.dropFirst("scope:".count))
                        .trimmingCharacters(in: .whitespaces).capitalized
                }
                j += 1
            }
            i = j

            result.append(InstalledSkill(
                category: scope,
                name: name,
                path: version.isEmpty ? "" : "v\(version)",
                agents: [],
                description: "",
                url: "",
                source: .claudePlugin
            ))
        }

        return result
    }

    private func parseInstalled(_ raw: String) -> [InstalledSkill] {
        let lines = stripANSI(raw).components(separatedBy: "\n")
        var result: [InstalledSkill] = []
        var currentCategory = "General"
        var i = 0

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            guard !trimmed.isEmpty else { i += 1; continue }

            // Category header: not indented, not "Global Skills"
            if !line.hasPrefix(" ") {
                if !trimmed.hasPrefix("Global") { currentCategory = trimmed }
                i += 1; continue
            }

            // Skill line: exactly 2-space indent
            if line.hasPrefix("  ") && !line.hasPrefix("    ") {
                let parts = trimmed.components(separatedBy: " ")
                let name = parts[0]
                let path = parts.count > 1 ? parts[1] : ""

                var agents: [String] = []
                if i + 1 < lines.count && lines[i + 1].hasPrefix("    ") {
                    let next = lines[i + 1].trimmingCharacters(in: .whitespaces)
                    if next.hasPrefix("Agents:") {
                        agents = String(next.dropFirst("Agents: ".count))
                            .components(separatedBy: ", ")
                        i += 1
                    }
                }

                result.append(InstalledSkill(
                    category: currentCategory,
                    name: name,
                    path: path,
                    agents: agents,
                    description: "",
                    url: ""
                ))
            }

            i += 1
        }

        return result
    }
}
