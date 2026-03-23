import Foundation
import Observation

@MainActor
@Observable
class SkillsService {
    var installedSkills: [InstalledSkill] = []
    var isLoadingInstalled = false
    var installationStatus: [String: InstallState] = [:]
    var uninstallingSkills: Set<String> = []
    var lastErrors: [SkillsError] = []

    /// Zuletzt übergebene Projekte — damit install()/uninstall() dieselben Projekte re-scannen können.
    private var lastProjects: [Project] = []

    /// Cache fuer Netz-Suchen: Query -> (Skills, Zeitstempel). 5 Minuten TTL.
    private var searchCache: [String: (skills: [Skill], timestamp: Date)] = [:]
    private let cacheDuration: TimeInterval = 300

    enum InstallState: Equatable {
        case installing, installed, failed(String)
    }

    enum SkillsError: Identifiable {
        case npxListFailed(String)
        case pluginListFailed(String)
        case projectScanFailed(projectName: String, detail: String)
        case uninstallFailed(skillName: String, detail: String)

        var id: String {
            switch self {
            case .npxListFailed(let d):                       return "npx_\(d)"
            case .pluginListFailed(let d):                    return "plugin_\(d)"
            case .projectScanFailed(let n, let d):            return "project_\(n)_\(d)"
            case .uninstallFailed(let n, let d):              return "uninstall_\(n)_\(d)"
            }
        }

        var localizedMessage: String {
            switch self {
            case .npxListFailed(let detail):
                return "Skills konnten nicht geladen werden: \(detail)"
            case .pluginListFailed(let detail):
                return "Plugins konnten nicht geladen werden: \(detail)"
            case .projectScanFailed(let name, let detail):
                return "Projekt \"\(name)\" konnte nicht gescannt werden: \(detail)"
            case .uninstallFailed(let name, let detail):
                return "\"\(name)\" konnte nicht deinstalliert werden: \(detail)"
            }
        }
    }

    private let shell = ShellService()

    // MARK: - Public API

    func findSkills(query: String) async throws -> [Skill] {
        let key = query.lowercased().trimmingCharacters(in: .whitespaces)
        if let cached = searchCache[key],
           Date().timeIntervalSince(cached.timestamp) < cacheDuration {
            return cached.skills
        }
        let output = try await shell.run("npx --yes skills find \(SkillParser.shellEscape(query)) 2>&1")
        let skills = SkillParser.parseSkills(output)
        let enriched = await DescriptionEnricher.enrichDescriptions(skills)
        searchCache[key] = (skills: enriched, timestamp: Date())
        return enriched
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
                cmd = "npx --yes skills add \(SkillParser.shellEscape(skill.packageId)) -g -y 2>&1"
            case .project(let path, _):
                cmd = "cd \(SkillParser.shellEscape(path)) && npx --yes skills add \(SkillParser.shellEscape(skill.packageId)) -y 2>&1"
            }
            _ = try await shell.run(cmd)
            installationStatus[skill.packageId] = .installed
            await loadInstalled()
        } catch {
            installationStatus[skill.packageId] = .failed(error.localizedDescription)
        }
    }

    func loadInstalled(projects: [Project]? = nil) async {
        if let projects { lastProjects = projects }
        isLoadingInstalled = true
        lastErrors = []
        searchCache.removeAll()
        defer { isLoadingInstalled = false }
        async let npxTask     = loadInstalledNpx()
        async let pluginTask  = loadInstalledPlugins()
        let (npxResult, pluginResult) = await (npxTask, pluginTask)
        if let err = npxResult.error { lastErrors.append(err) }
        if let err = pluginResult.error { lastErrors.append(err) }
        let projectResult = await loadProjectSkills(lastProjects)
        lastErrors.append(contentsOf: projectResult.errors)
        installedSkills = npxResult.skills + pluginResult.skills + projectResult.skills
    }

    private func loadInstalledNpx() async -> (skills: [InstalledSkill], error: SkillsError?) {
        let output: String
        do {
            output = try await shell.run("npx --yes skills list -g 2>&1")
        } catch {
            return ([], .npxListFailed(error.localizedDescription))
        }
        let parsed = SkillParser.parseInstalled(output)
        let urlMap = DescriptionEnricher.readSkillLock()
        let skills = parsed.map { skill in
            InstalledSkill(
                category: skill.category,
                name: skill.name,
                path: skill.path,
                agents: skill.agents,
                description: DescriptionEnricher.readSkillDescription(from: skill.path),
                url: urlMap[skill.name] ?? "",
                source: .npx
            )
        }
        return (skills, nil)
    }

    private func loadInstalledPlugins() async -> (skills: [InstalledSkill], error: SkillsError?) {
        let output: String
        do {
            output = try await shell.run("claude plugins list 2>&1")
        } catch {
            return ([], .pluginListFailed(error.localizedDescription))
        }
        return (SkillParser.parsePlugins(output, descriptionProvider: DescriptionEnricher.readPluginDescription), nil)
    }

    /// Scannt alle verlinkten Projekte parallel: projektlokale npx Skills + .claude/commands/*.md
    private func loadProjectSkills(_ projects: [Project]) async -> (skills: [InstalledSkill], errors: [SkillsError]) {
        guard !projects.isEmpty else { return ([], []) }
        return await withTaskGroup(of: (skills: [InstalledSkill], error: SkillsError?).self) { group in
            for project in projects {
                group.addTask { await self.loadSkillsForProject(project) }
            }
            var allSkills: [InstalledSkill] = []
            var allErrors: [SkillsError] = []
            for await result in group {
                allSkills += result.skills
                if let err = result.error { allErrors.append(err) }
            }
            return (allSkills, allErrors)
        }
    }

    private func loadSkillsForProject(_ project: Project) async -> (skills: [InstalledSkill], error: SkillsError?) {
        let escaped = SkillParser.shellEscape(project.path)
        let output: String
        do {
            output = try await shell.run("cd \(escaped) && npx --yes skills list --json 2>&1")
        } catch {
            return ([], .projectScanFailed(projectName: project.name, detail: error.localizedDescription))
        }
        guard let data = output.data(using: .utf8),
              let items = try? JSONDecoder().decode([[String: JSONValue]].self, from: data)
        else { return ([], nil) }

        let skills = items.compactMap { item -> InstalledSkill? in
            guard let name = item["name"]?.stringValue,
                  let path = item["path"]?.stringValue else { return nil }
            let agents = item["agents"]?.arrayValue?.compactMap(\.stringValue) ?? []
            return InstalledSkill(
                category: project.name,
                name: name,
                path: path,
                agents: agents,
                description: DescriptionEnricher.readSkillDescription(from: path),
                url: "",
                source: .npx
            )
        }
        return (skills, nil)
    }

    func uninstall(_ skill: InstalledSkill) async {
        uninstallingSkills.insert(skill.id)
        defer { uninstallingSkills.remove(skill.id) }
        let cmd: String
        switch skill.source {
        case .claudePlugin:
            cmd = "claude plugins uninstall \(SkillParser.shellEscape(skill.name)) 2>&1"
        case .npx:
            if skill.isGlobalInstall {
                cmd = "npx --yes skills remove \(SkillParser.shellEscape(skill.name)) -g -y 2>&1"
            } else if let agentsRange = skill.expandedPath.range(of: "/.agents/") {
                let projectPath = String(skill.expandedPath[..<agentsRange.lowerBound])
                cmd = "cd \(SkillParser.shellEscape(projectPath)) && npx --yes skills remove \(SkillParser.shellEscape(skill.name)) -y 2>&1"
            } else {
                cmd = "npx --yes skills remove \(SkillParser.shellEscape(skill.name)) -g -y 2>&1"
            }
        case .projectCommand:
            return
        }
        do {
            _ = try await shell.run(cmd)
        } catch {
            lastErrors.append(.uninstallFailed(skillName: skill.name, detail: error.localizedDescription))
        }
        await loadInstalled()
    }

    func isInstalled(_ skill: Skill) -> Bool {
        if case .installed = installationStatus[skill.id] { return true }
        return installedSkills.contains { $0.name == skill.name }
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
            let description = await DescriptionEnricher.fetchDescriptionFromURL(normalized)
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

                let description = SkillParser.extractDescriptionFromMarkdown(content)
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

}

// MARK: - JSON Decoding Helper

private enum JSONValue: Decodable {
    case string(String)
    case array([JSONValue])
    case other

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) { self = .string(s); return }
        if let a = try? c.decode([JSONValue].self) { self = .array(a); return }
        self = .other
    }

    var stringValue: String? { if case .string(let s) = self { return s }; return nil }
    var arrayValue: [JSONValue]? { if case .array(let a) = self { return a }; return nil }
}
