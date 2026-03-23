import SwiftUI

struct OnboardingView: View {
    @Environment(ProjectStore.self) var store
    @Environment(SkillsService.self) var skillsService
    @AppStorage("skillkit.onboardingCompleted") private var onboardingCompleted = false

    @State private var step = 0
    @State private var npxAvailable: Bool?
    @State private var claudeAvailable: Bool?
    @State private var isChecking = false

    // Step 2: Projekt hinzufuegen
    @State private var projectPath = ""
    @State private var projectName = ""
    @State private var detectedStacks: [TechStack] = []
    @State private var isDetectingStack = false

    // Step 3: Empfehlungen
    @State private var recommendations: [Skill] = []
    @State private var isLoadingRecs = false
    @State private var installingAll = false

    private let shell = ShellService()

    var body: some View {
        VStack(spacing: 0) {
            // Progress dots
            HStack(spacing: 8) {
                ForEach(0..<4) { i in
                    Circle()
                        .fill(i <= step ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: 8, height: 8)
                }
            }
            .padding(.top, 24)
            .padding(.bottom, 16)

            Spacer()

            Group {
                switch step {
                case 0: welcomeStep
                case 1: prerequisitesStep
                case 2: projectStep
                default: recommendationsStep
                }
            }
            .frame(maxWidth: 500)

            Spacer()

            // Navigation
            HStack {
                if step > 0 {
                    Button("Zurueck") { withAnimation { step -= 1 } }
                }
                Spacer()
                if step < 3 {
                    Button("Weiter") { advance() }
                        .buttonStyle(.borderedProminent)
                        .disabled(step == 1 && (npxAvailable != true))
                } else {
                    Button("Loslegen") {
                        onboardingCompleted = true
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(.horizontal, 40)
            .padding(.bottom, 28)
        }
        .frame(minWidth: 700, minHeight: 540)
    }

    // MARK: - Step 0: Willkommen

    private var welcomeStep: some View {
        VStack(spacing: 16) {
            Image(systemName: "wand.and.stars")
                .font(.system(size: 52))
                .foregroundStyle(Color.accentColor)

            Text("Willkommen bei SkillKit")
                .font(.largeTitle.bold())

            Text("Verwalte deine Claude Code Skills, Agents und Plugins an einem Ort. Installiere neue Skills, entdecke Empfehlungen fuer deine Projekte und behalte den Ueberblick.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 40)
        }
    }

    // MARK: - Step 1: Voraussetzungen

    private var prerequisitesStep: some View {
        VStack(spacing: 20) {
            Text("Voraussetzungen")
                .font(.title2.bold())

            Text("SkillKit benoetigt npx (Node.js) und optional Claude Code.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)

            VStack(spacing: 12) {
                prerequisiteRow(
                    name: "npx (Node.js)",
                    icon: "terminal",
                    status: npxAvailable,
                    required: true
                )
                prerequisiteRow(
                    name: "Claude Code CLI",
                    icon: "apple.terminal",
                    status: claudeAvailable,
                    required: false
                )
            }
            .padding(.horizontal, 40)

            if isChecking {
                ProgressView("Pruefe...")
                    .controlSize(.small)
            } else {
                Button("Erneut pruefen") { Task { await checkPrerequisites() } }
                    .buttonStyle(.bordered)
            }

            if npxAvailable == false {
                Text("npx wurde nicht gefunden. Bitte installiere Node.js (nodejs.org) und starte SkillKit neu.")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
            }
        }
        .task { await checkPrerequisites() }
    }

    private func prerequisiteRow(name: String, icon: String, status: Bool?, required: Bool) -> some View {
        HStack {
            Image(systemName: icon)
                .frame(width: 24)
                .foregroundStyle(.secondary)
            Text(name)
            if required {
                Text("(erforderlich)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("(optional)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Group {
                switch status {
                case .some(true):
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                case .some(false):
                    Image(systemName: required ? "xmark.circle.fill" : "minus.circle")
                        .foregroundStyle(required ? .red : .secondary)
                case .none:
                    ProgressView().controlSize(.small)
                }
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - Step 2: Projekt hinzufuegen

    private var projectStep: some View {
        VStack(spacing: 16) {
            Text("Erstes Projekt")
                .font(.title2.bold())

            Text("Fuge ein Projekt hinzu, um passende Skill-Empfehlungen zu erhalten. Du kannst diesen Schritt auch ueberspringen.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)

            if projectPath.isEmpty {
                Button {
                    pickFolder()
                } label: {
                    Label("Ordner auswaehlen...", systemImage: "folder.badge.plus")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    LabeledContent("Pfad") {
                        Text(projectPath.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    TextField("Projektname", text: $projectName)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(.quaternary)
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    if isDetectingStack {
                        LabeledContent("Tech-Stack") {
                            ProgressView().controlSize(.small)
                        }
                    } else if !detectedStacks.isEmpty {
                        LabeledContent("Erkannt") {
                            HStack(spacing: 4) {
                                ForEach(detectedStacks) { stack in
                                    Text(stack.rawValue)
                                        .font(.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(stack.color.opacity(0.15))
                                        .foregroundStyle(stack.color)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 40)

                Button("Anderen Ordner waehlen") { pickFolder() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    // MARK: - Step 3: Empfehlungen

    private var recommendationsStep: some View {
        VStack(spacing: 16) {
            Text("Empfohlene Skills")
                .font(.title2.bold())

            if isLoadingRecs {
                ProgressView("Lade Empfehlungen...")
            } else if recommendations.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.title)
                        .foregroundStyle(.secondary)
                    Text("Keine Empfehlungen verfuegbar.")
                        .foregroundStyle(.secondary)
                    Text("Du kannst nach dem Start in der Suche neue Skills finden.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(recommendations.prefix(5)) { skill in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(skill.name)
                                        .font(.headline)
                                    Text(skill.effectiveDescription.isEmpty ? skill.packageId : skill.effectiveDescription)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                Spacer()
                                statusBadge(for: skill)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(.quaternary)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding(.horizontal, 40)
                }
                .frame(maxHeight: 220)

                if !installingAll {
                    let uninstalled = recommendations.prefix(5).filter { !skillsService.isInstalled($0) }
                    if !uninstalled.isEmpty {
                        Button("Alle \(uninstalled.count) installieren") {
                            Task { await installAll(Array(uninstalled)) }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } else {
                    ProgressView("Installiere...")
                        .controlSize(.small)
                }
            }
        }
        .task(id: step) {
            guard step == 3 else { return }
            await loadRecommendations()
        }
    }

    @ViewBuilder
    private func statusBadge(for skill: Skill) -> some View {
        if skillsService.isInstalled(skill) {
            Label("Installiert", systemImage: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
        } else if case .installing = skillsService.installationStatus[skill.packageId] {
            ProgressView().controlSize(.small)
        } else if case .failed(let msg) = skillsService.installationStatus[skill.packageId] {
            Label(msg, systemImage: "xmark.circle")
                .font(.caption)
                .foregroundStyle(.red)
                .lineLimit(1)
        } else {
            Image(systemName: "arrow.down.circle")
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Actions

    private func advance() {
        withAnimation {
            if step == 2 && !projectPath.isEmpty && !projectName.isEmpty && !isDetectingStack {
                store.add(Project(name: projectName, path: projectPath, techStacks: detectedStacks))
            }
            step += 1
        }
    }

    private func checkPrerequisites() async {
        isChecking = true
        async let npxCheck: Bool = {
            return (try? await shell.run("which npx")) != nil
        }()
        async let claudeCheck: Bool = {
            return (try? await shell.run("which claude")) != nil
        }()
        npxAvailable = await npxCheck
        claudeAvailable = await claudeCheck
        isChecking = false
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        projectPath = url.path
        projectName = url.lastPathComponent
        isDetectingStack = true
        let folderPath = url.path
        Task {
            let detected: [TechStack] = await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(returning: ProjectAnalyzer().detectTechStacks(at: folderPath))
                }
            }
            detectedStacks = detected
            isDetectingStack = false
        }
    }

    private func loadRecommendations() async {
        guard recommendations.isEmpty else { return }
        isLoadingRecs = true

        let query: String
        if !detectedStacks.isEmpty {
            query = detectedStacks.map(\.searchQuery).joined(separator: " ")
        } else {
            query = "popular skills"
        }

        let results = (try? await skillsService.findSkills(query: query)) ?? []
        var seen = Set<String>()
        recommendations = results.filter { seen.insert($0.name).inserted }
        isLoadingRecs = false
    }

    private func installAll(_ skills: [Skill]) async {
        installingAll = true
        for skill in skills {
            await skillsService.install(skill, scope: .global)
        }
        installingAll = false
    }
}
