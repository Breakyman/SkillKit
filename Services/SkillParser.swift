import Foundation

/// Reine Parsing-Funktionen fuer CLI-Output — kein @MainActor, perfekt testbar.
struct SkillParser {

    // MARK: - ANSI Stripping

    static func stripANSI(_ s: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: "\\x1b(?:[@-Z\\\\-_]|\\[[0-?]*[ -/]*[@-~])"
        ) else { return s }
        let range = NSRange(s.startIndex..., in: s)
        return regex.stringByReplacingMatches(in: s, range: range, withTemplate: "")
    }

    // MARK: - Shell Escaping

    static func shellEscape(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    // MARK: - Parse `npx skills find` Output

    static func parseSkills(_ raw: String) -> [Skill] {
        let lines = stripANSI(raw)
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }

        var skills: [Skill] = []
        var i = 0

        while i < lines.count {
            let line = lines[i]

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

    // MARK: - Parse `npx skills list -g` Output

    static func parseInstalled(_ raw: String) -> [InstalledSkill] {
        let lines = stripANSI(raw).components(separatedBy: "\n")
        var result: [InstalledSkill] = []
        var currentCategory = "General"
        var i = 0

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            guard !trimmed.isEmpty else { i += 1; continue }

            if !line.hasPrefix(" ") {
                if !trimmed.hasPrefix("Global") { currentCategory = trimmed }
                i += 1; continue
            }

            if line.hasPrefix("  ") && !line.hasPrefix("    ") {
                let parts = trimmed.components(separatedBy: " ")
                let name = parts[0]

                guard !name.hasSuffix(":") else { i += 1; continue }

                let path = parts.count > 1 ? parts[1] : ""

                var agents: [String] = []
                if i + 1 < lines.count {
                    let nextLine = lines[i + 1]
                    let nextTrimmed = nextLine.trimmingCharacters(in: .whitespaces)
                    if nextLine.hasPrefix("  ") && nextTrimmed.hasPrefix("Agents:") {
                        agents = String(nextTrimmed.dropFirst("Agents:".count))
                            .trimmingCharacters(in: .whitespaces)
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

    // MARK: - Parse `claude plugins list` Output

    static func parsePlugins(_ raw: String, descriptionProvider: (_ name: String, _ registry: String, _ version: String) -> String = { _, _, _ in "" }) -> [InstalledSkill] {
        let lines = stripANSI(raw).components(separatedBy: "\n")
        var result: [InstalledSkill] = []
        var i = 0

        while i < lines.count {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)

            guard trimmed.hasPrefix("❯") else { i += 1; continue }

            let nameRaw = String(trimmed.dropFirst())
                .trimmingCharacters(in: .whitespaces)
            let nameParts = nameRaw.components(separatedBy: "@")
            let name     = nameParts.first.map { $0.trimmingCharacters(in: .whitespaces) } ?? nameRaw
            let registry = nameParts.count > 1 ? nameParts[1].trimmingCharacters(in: .whitespaces) : ""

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

            let description = descriptionProvider(name, registry, version)
            let pluginPath: String = (!registry.isEmpty && !version.isEmpty)
                ? "\(NSHomeDirectory())/.claude/plugins/cache/\(registry)/\(name)/\(version)"
                : ""

            result.append(InstalledSkill(
                category: scope,
                name: name,
                path: pluginPath,
                agents: [],
                description: description,
                url: "",
                source: .claudePlugin
            ))
        }

        return result
    }

    // MARK: - Extract Description from Markdown

    static func extractDescriptionFromMarkdown(_ content: String) -> String {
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
}
