import SwiftUI

private enum DiscoveryState {
    case idle, loading, completed
}

struct ProjectDetailView: View {
    @Environment(SkillsService.self) var skillsService
    let project: Project

    @State private var skills: [Skill] = []
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var searchText = ""

    @State private var discoveredByKind: [SkillKind: [Skill]] = [:]
    @State private var discoveryState: DiscoveryState = .idle

    private var recommendedNames: Set<String> {
        Set(project.techStacks.flatMap { $0.skillRecommendations.map(\.name) })
    }

    var recommendedSkills: [Skill] {
        skills.filter { recommendedNames.contains($0.name) }
    }

    var installedSkills: [Skill] {
        skills.filter { skillsService.isInstalled($0) && !recommendedNames.contains($0.name) }
    }

    var newSkills: [Skill] {
        skills.filter { !skillsService.isInstalled($0) && !recommendedNames.contains($0.name) }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(alignment: .center) {
                Image(systemName: "folder.fill")
                    .font(.title)
                    .foregroundStyle(Color.accentColor)

                VStack(alignment: .leading, spacing: 4) {
                    Text(project.name)
                        .font(.title.bold())
                    Text(project.displayPath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 6) {
                    ForEach(project.techStacks) { stack in
                        Text(stack.rawValue)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(stack.color.opacity(0.12))
                            .foregroundStyle(stack.color)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(stack.color.opacity(0.25), lineWidth: 0.75)
                            )
                    }
                }
            }
            .padding()
            .background(.bar)

            Divider()

            // Content
            Group {
                if isLoading {
                    ProgressView("Suche Skills...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let error = loadError {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundStyle(.orange)
                        Text(error).foregroundStyle(.secondary)
                        Button("Erneut versuchen") {
                            Task { await loadRecommended() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if skills.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "sparkles")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("Keine Skills gefunden")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {

                            // Section 0: Empfohlen für dieses Projekt
                            if !recommendedSkills.isEmpty {
                                let stackNames = project.techStacks.map(\.rawValue).joined(separator: ", ")
                                SectionHeader(
                                    title: "Empfohlen für dieses Projekt",
                                    subtitle: stackNames,
                                    icon: "star.fill",
                                    color: .orange
                                )

                                LazyVGrid(
                                    columns: [GridItem(.adaptive(minimum: 340), spacing: 14)],
                                    spacing: 14
                                ) {
                                    ForEach(recommendedSkills) { skill in
                                        SkillCardView(skill: skill, recommendationReason: recommendationReason(for: skill), matchingProjects: [project])
                                    }
                                }
                                .padding(.horizontal)
                                .padding(.bottom, 20)
                            }

                            // Section 1: Weitere bereits installierte Skills
                            if !installedSkills.isEmpty {
                                SectionHeader(
                                    title: "Weitere globale Skills",
                                    subtitle: "\(installedSkills.count) bereits installiert",
                                    icon: "checkmark.seal.fill",
                                    color: .green
                                )

                                LazyVGrid(
                                    columns: [GridItem(.adaptive(minimum: 340), spacing: 14)],
                                    spacing: 14
                                ) {
                                    ForEach(installedSkills) { skill in
                                        SkillCardView(skill: skill)
                                    }
                                }
                                .padding(.horizontal)
                                .padding(.bottom, 20)
                            }

                            // Section 2: Weitere neue Skills entdecken
                            if !newSkills.isEmpty {
                                SectionHeader(
                                    title: "Weitere Skills entdecken",
                                    subtitle: "\(newSkills.count) neue Skills",
                                    icon: "sparkles",
                                    color: .blue
                                )

                                LazyVGrid(
                                    columns: [GridItem(.adaptive(minimum: 340), spacing: 14)],
                                    spacing: 14
                                ) {
                                    ForEach(newSkills) { skill in
                                        SkillCardView(skill: skill, matchingProjects: [project])
                                    }
                                }
                                .padding(.horizontal)
                                .padding(.bottom, 20)
                            }

                            // Section 3: Netz-Discovery
                            networkDiscoverySection
                        }
                        .padding(.top, 8)
                    }
                }
            }
        }
        .navigationTitle(project.name)
        .navigationSubtitle(project.displayPath)
        .searchable(text: $searchText, prompt: "Skills suchen...")
        .onSubmit(of: .search) {
            Task { await search(searchText) }
        }
        .onChange(of: searchText) { _, newValue in
            if newValue.isEmpty {
                Task { await loadRecommended() }
            }
        }
        .toolbar {
            ToolbarItem {
                Button {
                    Task { await discoverFromNetwork() }
                } label: {
                    Label("Im Netz suchen", systemImage: "network")
                }
                .disabled(discoveryState == .loading)
            }
        }
        .task(id: project.id) {
            discoveryState = .idle
            discoveredByKind = [:]
            await loadRecommended()
        }
    }

    private func loadRecommended() async {
        let query = project.techStacks.map { $0.searchQuery }.joined(separator: " ")
        await search(query.isEmpty ? "general development" : query)
    }

    private func search(_ query: String) async {
        isLoading = true
        loadError = nil
        do {
            skills = try await skillsService.findSkills(query: query)
        } catch {
            loadError = error.localizedDescription
        }
        isLoading = false
    }

    /// Gibt den Empfehlungsgrund für einen Skill basierend auf den Tech-Stacks des Projekts zurück.
    private func recommendationReason(for skill: Skill) -> String? {
        for stack in project.techStacks {
            if let rec = stack.skillRecommendations.first(where: { $0.name == skill.name }) {
                return rec.reason
            }
        }
        return nil
    }

    private func discoverFromNetwork() async {
        discoveryState = .loading
        discoveredByKind = await skillsService.discoverSkills(for: project.techStacks)
        discoveryState = .completed
    }

    @ViewBuilder
    private var networkDiscoverySection: some View {
        Divider().padding(.horizontal).padding(.bottom, 8)

        if discoveryState == .loading {
            ProgressView("Suche im Netz nach Skills, Agents & Plugins...")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)

        } else if discoveryState == .idle {
            VStack(spacing: 10) {
                Label("Im Netz entdecken", systemImage: "network")
                    .font(.headline)
                Text("Sucht nach passenden Skills, Agents und Plugins basierend auf den Tech-Stacks dieses Projekts.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                Button("Im Netz suchen") {
                    Task { await discoverFromNetwork() }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(.quaternary)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal)
            .padding(.bottom, 20)

        } else {
            let kindOrder: [SkillKind] = [.skill, .agent, .plugin]
            ForEach(kindOrder, id: \.self) { kind in
                let items = (discoveredByKind[kind] ?? []).filter { !skillsService.isInstalled($0) }
                if !items.isEmpty {
                    SectionHeader(
                        title: kind.rawValue + " im Netz",
                        subtitle: "\(items.count) gefunden",
                        icon: kind.icon,
                        color: kind == .skill ? .blue : kind == .agent ? .purple : .orange
                    )
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 340), spacing: 14)],
                        spacing: 14
                    ) {
                        ForEach(items) { skill in
                            SkillCardView(
                                skill: skill,
                                recommendationReason: recommendationReason(for: skill),
                                matchingProjects: [project]
                            )
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
            }
        }
    }
}

// MARK: - Section Header

struct SectionHeader: View {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(color)
            Text(title)
                .font(.title3.weight(.semibold))
            Text("·")
                .foregroundStyle(.tertiary)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }
}
