import SwiftUI

struct SkillSearchView: View {
    @Environment(SkillsService.self) var skillsService
    @Environment(ProjectStore.self) var store

    @State private var searchText = ""
    @State private var networkSkills: [Skill] = []
    @State private var urlSkill: Skill? = nil
    @State private var isSearching = false
    @State private var hasSearched = false
    @State private var loadError: String?

    private let suggestions = [
        "SwiftUI", "TypeScript", "React", "Python",
        "Testing", "Performance", "API Design", "KI", "Datenbank"
    ]

    // Lokale Treffer aus installierten Skills (sofortige Filterung)
    private var localMatches: [InstalledSkill] {
        let q = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard q.count >= 2, !isURL else { return [] }
        return skillsService.installedSkills.filter {
            $0.name.lowercased().contains(q) ||
            $0.effectiveDescription.lowercased().contains(q) ||
            $0.category.lowercased().contains(q)
        }
    }

    private var isURL: Bool {
        searchText.hasPrefix("https://") || searchText.hasPrefix("http://")
    }

    var body: some View {
        VStack(spacing: 0) {
            searchHeader
            Divider()

            Group {
                if isSearching {
                    ProgressView(isURL ? "Lade Skill von URL..." : "Suche im Netz...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                } else if let error = loadError {
                    errorView(error)

                } else if !hasSearched && localMatches.isEmpty {
                    emptyState

                } else {
                    resultsList
                }
            }
        }
        .navigationTitle("Skills suchen")
        .onChange(of: searchText) {
            // Netz-Ergebnisse beim Tippen zurücksetzen (nicht bei URL-Eingabe)
            if !isURL {
                networkSkills = []
                urlSkill = nil
                hasSearched = false
                loadError = nil
            }
        }
    }

    // MARK: - Sub-Views

    private var searchHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                // URL-Badge oder normales Lupen-Icon
                if isURL {
                    Image(systemName: "link")
                        .foregroundStyle(.blue)
                        .font(.caption.weight(.semibold))
                } else {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                }

                TextField("Name, Anforderung oder GitHub-URL...", text: $searchText)
                    .textFieldStyle(.plain)
                    .onSubmit { Task { await trigger() } }

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                        networkSkills = []
                        urlSkill = nil
                        hasSearched = false
                        loadError = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)

                    Button(isURL ? "Prüfen" : "Im Netz suchen") {
                        Task { await trigger() }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
            .padding(10)
            .background(isURL ? .blue.opacity(0.06) : Color(.quaternarySystemFill))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isURL ? .blue.opacity(0.3) : .clear, lineWidth: 1)
            )

            // URL-Hinweis
            if isURL {
                Label("GitHub-URL erkannt — skill wird direkt geladen",
                      systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.blue)
            } else if !hasSearched {
                // Vorschläge
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions, id: \.self) { suggestion in
                            Button {
                                searchText = suggestion
                                Task { await trigger() }
                            } label: {
                                Text(suggestion)
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(.blue.opacity(0.08))
                                    .foregroundStyle(.blue)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding()
        .background(.bar)
    }

    private var resultsList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {

                // 1. URL-Ergebnis
                if let skill = urlSkill {
                    SectionHeader(title: "Von URL geladen", subtitle: skill.url,
                                  icon: "link", color: .blue)
                    SkillCardView(
                        skill: skill,
                        recommendationReason: topRecommendationReason(for: skill),
                        matchingProjects: matchingProjects(for: skill)
                    )
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }

                // 2. Lokale Treffer (aus installierten Skills)
                if !localMatches.isEmpty {
                    SectionHeader(
                        title: "Lokal installiert",
                        subtitle: "\(localMatches.count) Treffer",
                        icon: "checkmark.seal.fill", color: .green
                    )
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 340), spacing: 14)],
                        spacing: 14
                    ) {
                        ForEach(localMatches) { skill in
                            InstalledSkillCard(skill: skill)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }

                // 3. Netz-Ergebnisse — zuerst passende, dann Rest
                let matched   = networkSkills.filter { !matchingProjects(for: $0).isEmpty }
                let unmatched = networkSkills.filter {  matchingProjects(for: $0).isEmpty }

                if !matched.isEmpty {
                    SectionHeader(
                        title: "Passend für deine Projekte",
                        subtitle: "\(matched.count) Skills",
                        icon: "checkmark.circle.fill", color: .green
                    )
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 340), spacing: 14)],
                        spacing: 14
                    ) {
                        ForEach(matched) { skill in
                            SkillCardView(
                                skill: skill,
                                recommendationReason: topRecommendationReason(for: skill),
                                matchingProjects: matchingProjects(for: skill)
                            )
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }

                if !unmatched.isEmpty {
                    SectionHeader(
                        title: hasSearched && matched.isEmpty ? "Suchergebnisse" : "Weitere Ergebnisse",
                        subtitle: "\(unmatched.count) Skills",
                        icon: "sparkles", color: .blue
                    )
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 340), spacing: 14)],
                        spacing: 14
                    ) {
                        ForEach(unmatched) { skill in
                            SkillCardView(skill: skill)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }

                // Nichts gefunden
                if urlSkill == nil && localMatches.isEmpty && networkSkills.isEmpty && hasSearched {
                    VStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .font(.largeTitle).foregroundStyle(.secondary)
                        Text("Keine Ergebnisse für \"\(searchText)\"")
                            .foregroundStyle(.secondary)
                        Text("Versuche einen anderen Suchbegriff.")
                            .font(.caption).foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 60)
                }
            }
            .padding(.top, 8)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles.magnifyingglass")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Skill-Suche")
                .font(.title2.weight(.semibold))
            Text("Tippe einen Namen oder eine Anforderung — zuerst werden deine installierten Skills durchsucht, dann das Netz.\n\nDu kannst auch eine GitHub-URL oder Repo-Adresse eingeben.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func errorView(_ error: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle).foregroundStyle(.orange)
            Text(error).foregroundStyle(.secondary)
            Button("Erneut versuchen") { Task { await trigger() } }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions

    private func trigger() async {
        let text = searchText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }

        isSearching = true
        hasSearched = true
        loadError = nil
        urlSkill = nil
        networkSkills = []

        if isURL {
            urlSkill = await skillsService.fetchSkill(from: text)
            if urlSkill == nil { loadError = "Kein Skill unter dieser URL gefunden." }
        } else {
            do {
                networkSkills = try await skillsService.findSkills(query: text)
            } catch {
                loadError = error.localizedDescription
            }
        }
        isSearching = false
    }

    // MARK: - Helpers

    private func matchingProjects(for skill: Skill) -> [Project] {
        store.projects.filter { project in
            project.techStacks.contains { stack in
                stack.skillRecommendations.contains { $0.name == skill.name }
            }
        }
    }

    private func topRecommendationReason(for skill: Skill) -> String? {
        for project in store.projects {
            for stack in project.techStacks {
                if let rec = stack.skillRecommendations.first(where: { $0.name == skill.name }) {
                    return rec.reason
                }
            }
        }
        return nil
    }
}
