import Foundation

/// Laedt und reichert Skill-Beschreibungen an — von GitHub, SKILL.md oder plugin.json.
struct DescriptionEnricher {

    // MARK: - Batch Enrichment

    static func enrichDescriptions(_ skills: [Skill]) async -> [Skill] {
        let needsEnrichment = skills.filter { $0.effectiveDescription.isEmpty }
        guard !needsEnrichment.isEmpty else { return skills }

        let fetched: [(String, String)] = await withTaskGroup(of: (String, String).self) { group in
            for skill in needsEnrichment {
                let packageId = skill.packageId
                let url = skill.url
                group.addTask {
                    var desc = ""
                    if !url.isEmpty { desc = await fetchDescriptionFromURL(url) }
                    if desc.isEmpty  { desc = await fetchDescriptionFromPackageId(packageId) }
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

    // MARK: - URL-basierte Beschreibung

    static func fetchDescriptionFromURL(_ urlString: String) async -> String {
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
        return SkillParser.extractDescriptionFromMarkdown(content)
    }

    // MARK: - PackageId-basierte Beschreibung

    static func fetchDescriptionFromPackageId(_ packageId: String) async -> String {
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
                let desc = SkillParser.extractDescriptionFromMarkdown(content)
                if !desc.isEmpty { return desc }
            }
        }
        return ""
    }

    // MARK: - Lokale Beschreibung lesen

    static func readSkillDescription(from path: String) -> String {
        let expanded = path.replacingOccurrences(of: "~", with: NSHomeDirectory())
        let candidates = [expanded, "\(expanded)/SKILL.md", "\(expanded)/skill.md"]
        guard let content = candidates.compactMap({ try? String(contentsOfFile: $0, encoding: .utf8) }).first
        else { return "" }
        return SkillParser.extractDescriptionFromMarkdown(content)
    }

    // MARK: - Skill-Lock

    static func readSkillLock() -> [String: String] {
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

    // MARK: - Plugin-Beschreibung

    static func readPluginDescription(name: String, registry: String, version: String) -> String {
        guard !registry.isEmpty, !version.isEmpty else { return "" }
        let jsonPath = "\(NSHomeDirectory())/.claude/plugins/cache/\(registry)/\(name)/\(version)/.claude-plugin/plugin.json"
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: jsonPath)),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let desc = json["description"] as? String else { return "" }
        return desc
    }
}
