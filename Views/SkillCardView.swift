import SwiftUI

struct SkillCardView: View {
    @Environment(SkillsService.self) var skillsService
    let skill: Skill
    /// Optionaler Grund, warum dieser Skill für das aktuelle Projekt empfohlen wird
    var recommendationReason: String? = nil
    /// Projekte, die von diesem Skill profitieren würden (für globale Suche)
    var matchingProjects: [Project] = []

    @State private var isHovered = false

    var installState: SkillsService.InstallState? { skillsService.installationStatus[skill.id] }
    var alreadyInstalled: Bool { skillsService.isInstalled(skill) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Empfehlungs-Badge
            if let reason = recommendationReason {
                Label(reason, systemImage: "sparkles")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.blue.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(.blue.opacity(0.25), lineWidth: 0.75)
                    )
            }

            // Title + install button
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    if let source = skill.sourceURL {
                        Button {
                            NSWorkspace.shared.open(source)
                        } label: {
                            Text(skill.name)
                                .font(.headline)
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text(skill.name).font(.headline)
                    }
                    if let installs = skill.installs {
                        PopularityBadge(installs: installs, count: skill.installCount)
                    }
                }
                Spacer()
                installButton
            }

            // Beschreibung
            if !skill.effectiveDescription.isEmpty {
                Text(skill.effectiveDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Installationspfade (bei installierten Skills)
            let installedEntries = skillsService.installedSkills.filter { $0.name == skill.name }
            if !installedEntries.isEmpty {
                ForEach(installedEntries) { entry in
                    Button {
                        NSWorkspace.shared.open(URL(fileURLWithPath: entry.expandedPath))
                    } label: {
                        Label(entry.displayPath, systemImage: "folder")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .buttonStyle(.plain)
                    .help("Im Finder öffnen")
                }
            }

            Divider()

            // Commands
            CommandRow(label: "Installieren", text: skill.installCommand)
            CommandRow(label: "Aufrufen", text: skill.usageCommand)

            if !skill.url.isEmpty, let url = URL(string: skill.url) {
                Button {
                    NSWorkspace.shared.open(url)
                } label: {
                    Label("Mehr erfahren", systemImage: "arrow.up.right.square")
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }

            // Passend für Projekte (nur in der globalen Suche)
            if !matchingProjects.isEmpty {
                Divider()
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                    Text("Passend für:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ForEach(matchingProjects) { project in
                        Text(project.name)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(.green.opacity(0.1))
                            .foregroundStyle(.green)
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(
            color: .black.opacity(isHovered ? 0.14 : 0.08),
            radius: isHovered ? 14 : 10,
            y: isHovered ? 6 : 4
        )
        .scaleEffect(isHovered ? 1.01 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: isHovered)
        .onHover { isHovered = $0 }
    }

    @ViewBuilder
    var installButton: some View {
        switch installState {
        case .installing:
            ProgressView().controlSize(.small)
        case .installed:
            Label("Installiert", systemImage: "checkmark.circle.fill")
                .font(.caption).foregroundStyle(.green)
        case .failed:
            Label("Fehler", systemImage: "xmark.circle")
                .font(.caption).foregroundStyle(.red)
        case .none:
            if alreadyInstalled {
                let matched = skillsService.installedSkills.filter { $0.name == skill.name && $0.source == .npx }
                if matched.isEmpty {
                    Label("Installiert", systemImage: "checkmark.circle.fill")
                        .font(.caption).foregroundStyle(.green)
                } else {
                    Menu {
                        ForEach(matched) { installed in
                            Button(role: .destructive) {
                                Task { await skillsService.uninstall(installed) }
                            } label: {
                                Label("Aus \(installed.locationLabel) entfernen", systemImage: "trash")
                            }
                        }
                    } label: {
                        Label("Installiert", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            } else if matchingProjects.isEmpty {
                Button("Installieren") {
                    Task { await skillsService.install(skill) }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
                .tint(.accentColor)
            } else {
                Menu {
                    Button {
                        Task { await skillsService.install(skill, scope: .global) }
                    } label: {
                        Label("Global installieren", systemImage: "globe")
                    }
                    Divider()
                    ForEach(matchingProjects) { project in
                        Button {
                            Task {
                                await skillsService.install(
                                    skill,
                                    scope: .project(path: project.path, name: project.name)
                                )
                            }
                        } label: {
                            Label("In \(project.name)", systemImage: "folder")
                        }
                    }
                } label: {
                    Label("Installieren", systemImage: "chevron.down")
                        .labelStyle(.titleAndIcon)
                }
                .menuStyle(.borderedButton)
                .controlSize(.regular)
            }
        }
    }
}

// MARK: - Popularity Badge

struct PopularityBadge: View {
    let installs: String
    let count: Int

    private var icon: String {
        if count >= 10_000 { return "flame.fill" }
        if count >= 1_000  { return "arrow.up.circle.fill" }
        return "arrow.down.circle"
    }

    private var color: Color {
        if count >= 10_000 { return .orange }
        if count >= 1_000  { return .green }
        if count >= 100    { return .blue }
        return .secondary
    }

    var body: some View {
        Label("\(installs) Installs", systemImage: icon)
            .font(.caption2.weight(.medium))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(color.opacity(0.1))
            .clipShape(Capsule())
    }
}

struct CommandRow: View {
    let label: String
    let text: String
    @State private var copied = false

    var body: some View {
        HStack(spacing: 8) {
            Text(label + ":")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 80, alignment: .leading)

            Text(text)
                .font(.caption.monospaced())
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(.quaternary)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                )

            Spacer()

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                copied = true
                Task {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    copied = false
                }
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .foregroundStyle(copied ? .green : .secondary)
            }
            .buttonStyle(.plain)
            .font(.caption)
        }
    }
}
