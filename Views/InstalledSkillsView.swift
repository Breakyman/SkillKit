import SwiftUI

struct InstalledSkillsView: View {
    @Environment(SkillsService.self) var skillsService
    @Environment(ProjectStore.self) var store
    @AppStorage("skillkit.autoRefreshOnActivate") private var autoRefreshOnActivate = true
    @State private var searchText = ""
    @State private var expandedCategories: Set<String> = []
    @State private var toastMessage: ToastMessage?

    var filtered: [InstalledSkill] {
        guard !searchText.isEmpty else { return skillsService.installedSkills }
        return skillsService.installedSkills.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.category.localizedCaseInsensitiveContains(searchText)
        }
    }

    /// Gruppiert nach SkillKind (Skills / Agents / Plugins), innerhalb nach Kategorie
    var byKind: [(kind: SkillKind, groups: [(key: String, value: [InstalledSkill])])] {
        let kindOrder: [SkillKind] = [.skill, .agent, .plugin]
        return kindOrder.compactMap { kind in
            let items = filtered.filter { $0.kind == kind }
            guard !items.isEmpty else { return nil }
            let groups = Dictionary(grouping: items, by: { $0.category })
                .sorted { $0.key < $1.key }
            return (kind, groups)
        }
    }

    private func kindColor(_ kind: SkillKind) -> Color {
        switch kind {
        case .skill:  return .blue
        case .agent:  return .purple
        case .plugin: return .orange
        }
    }

    var body: some View {
        Group {
            if skillsService.isLoadingInstalled {
                ProgressView("Lade installierte Skills...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if skillsService.installedSkills.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tray").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Keine Skills installiert").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(byKind, id: \.kind) { section in
                            let color = kindColor(section.kind)
                            let total = section.groups.reduce(0) { $0 + $1.value.count }

                            // Kind-Header (Skills / Agents / Plugins)
                            HStack(spacing: 8) {
                                Image(systemName: section.kind.icon)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(color)
                                Text(section.kind.rawValue)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.primary)
                                Text("·  \(total)")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                Spacer()
                            }
                            .padding(.horizontal)
                            .padding(.top, 14)
                            .padding(.bottom, 4)

                            ForEach(section.groups, id: \.key) { group in
                                CategorySection(
                                    category: group.key,
                                    skills: group.value,
                                    accentColor: color,
                                    isExpanded: Binding(
                                        get: { expandedCategories.contains(group.key) },
                                        set: { open in
                                            if open { expandedCategories.insert(group.key) }
                                            else { expandedCategories.remove(group.key) }
                                        }
                                    )
                                )
                                Divider().padding(.horizontal)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Globale Skills")
        .searchable(text: $searchText, prompt: "Filtern...")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await skillsService.loadInstalled(projects: store.projects) }
                } label: {
                    Label("Aktualisieren", systemImage: "arrow.clockwise")
                }
            }
            ToolbarItem(placement: .automatic) {
                HStack(spacing: 10) {
                    StatPill(
                        value: skillsService.installedSkills.count,
                        label: "Skills",
                        icon: "checkmark.seal.fill",
                        color: .green
                    )
                    StatPill(
                        value: byKind.reduce(0) { $0 + $1.groups.count },
                        label: "Kategorien",
                        icon: "square.grid.2x2.fill",
                        color: .blue
                    )
                }
            }
        }
        .task {
            await skillsService.loadInstalled(projects: store.projects)
            expandedCategories = Set(byKind.flatMap { $0.groups.map { $0.key } })
        }
        .onChange(of: skillsService.installedSkills.count) {
            // Neue Kategorien aufklappen, aber manuell zugeklappte unberührt lassen
            let allCategories = Set(byKind.flatMap { $0.groups.map { $0.key } })
            expandedCategories.formUnion(allCategories)
        }
        .onChange(of: skillsService.lastErrors.count) {
            if let first = skillsService.lastErrors.first {
                toastMessage = .error(first.localizedMessage)
            }
        }
        .toast($toastMessage)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            guard autoRefreshOnActivate else { return }
            Task { await skillsService.loadInstalled(projects: store.projects) }
        }
    }
}

// MARK: - Category Section

struct CategorySection: View {
    let category: String
    let skills: [InstalledSkill]
    var accentColor: Color = Color.accentColor
    @Binding var isExpanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Clickable header
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 0) {
                    // Farbiger Akzentstreifen links
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(accentColor.opacity(0.7))
                        .frame(width: 3, height: 16)
                        .padding(.leading, 16)
                        .padding(.trailing, 10)

                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 12)
                    Image(systemName: "folder.fill")
                        .font(.caption)
                        .foregroundStyle(accentColor.opacity(0.8))
                        .padding(.leading, 6)
                    Text(category)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .padding(.leading, 6)
                    Text("·  \(skills.count)")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .padding(.leading, 4)
                    Spacer()
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 320), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(skills) { skill in
                        InstalledSkillCard(skill: skill)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

// MARK: - Stat Pill

struct StatPill: View {
    let value: Int
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).foregroundStyle(color).font(.caption)
            Text("\(value)").font(.headline)
            Text(label).font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Installed Skill Card

struct InstalledSkillCard: View {
    @Environment(SkillsService.self) var skillsService
    @AppStorage("skillkit.showDescriptions") private var showDescriptions = true
    let skill: InstalledSkill
    @State private var confirmUninstall = false

    var isUninstalling: Bool { skillsService.uninstallingSkills.contains(skill.id) }

    private var kindColor: Color {
        switch skill.kind {
        case .skill:  return .blue
        case .agent:  return .purple
        case .plugin: return .orange
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // SkillKind-Badge oben
            Label(skill.kind.rawValue, systemImage: skill.kind.icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(kindColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(kindColor.opacity(0.1))
                .clipShape(Capsule())

            // Name + copy button
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.caption)
                    .padding(.top, 2)
                Text(skill.name)
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 4)
                CopyButton(text: skill.usageCommand, label: "Kopieren")
                if skill.source == .npx || skill.source == .claudePlugin {
                    if isUninstalling {
                        ProgressView().controlSize(.small)
                    } else {
                        Button {
                            confirmUninstall = true
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.red.opacity(0.7))
                        }
                        .buttonStyle(.plain)
                        .help("Deinstallieren")
                        .confirmationDialog(
                            "\"\(skill.name)\" deinstallieren?",
                            isPresented: $confirmUninstall,
                            titleVisibility: .visible
                        ) {
                            Button("Deinstallieren", role: .destructive) {
                                Task { await skillsService.uninstall(skill) }
                            }
                            Button("Abbrechen", role: .cancel) {}
                        } message: {
                            Text(skill.source == .claudePlugin
                                 ? "Das Plugin wird deinstalliert. Claude Code muss danach neu gestartet werden."
                                 : "Der Skill wird entfernt und steht danach nicht mehr zur Verfügung.")
                        }
                    }
                }
            }

            // Beschreibung
            if showDescriptions, !skill.effectiveDescription.isEmpty {
                Text(skill.effectiveDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Pfad (npx/projectCommand → Finder) oder Version (claudePlugin → Text)
            switch skill.source {
            case .npx, .projectCommand:
                Button {
                    NSWorkspace.shared.open(URL(fileURLWithPath: skill.expandedPath))
                } label: {
                    Text(skill.displayPath)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .buttonStyle(.plain)
                .help("Im Finder öffnen")
            case .claudePlugin:
                if !skill.path.isEmpty {
                    Button {
                        NSWorkspace.shared.open(URL(fileURLWithPath: skill.expandedPath))
                    } label: {
                        Text(skill.displayPath)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .buttonStyle(.plain)
                    .help("Im Finder öffnen")
                }
            }

            if let url = skill.githubURL {
                Button {
                    NSWorkspace.shared.open(url)
                } label: {
                    Label("Mehr erfahren", systemImage: "arrow.up.right.square")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }

            Divider()

            // Command + agent badges
            HStack(spacing: 6) {
                Text(skill.usageCommand)
                    .font(.caption.monospaced())
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(.quaternary)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                    )
                Spacer()
                HStack(spacing: 4) {
                    ForEach(skill.agents.prefix(2), id: \.self) { agent in
                        Text(agent)
                            .font(.caption2)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(.blue.opacity(0.1))
                            .foregroundStyle(.blue)
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}
