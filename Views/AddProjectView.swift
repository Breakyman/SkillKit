import SwiftUI

struct AddProjectView: View {
    @Environment(ProjectStore.self) var store
    @Environment(\.dismiss) var dismiss

    @State private var path = ""
    @State private var name = ""
    @State private var stacks: [TechStack] = []
    @State private var isDetectingStack = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Projekt hinzufügen")
                .font(.title2.bold())

            if path.isEmpty {
                HStack {
                    Spacer()
                    Button("Ordner auswählen...") { pickFolder() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    Spacer()
                }
                .frame(maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    LabeledContent("Pfad") {
                        Text(path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    TextField("Projektname", text: $name)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(.quaternary)
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    if isDetectingStack {
                        LabeledContent("Tech-Stack") {
                            ProgressView().controlSize(.small)
                        }
                    } else if stacks.isEmpty {
                        LabeledContent("Tech-Stack") {
                            Text("Keiner erkannt")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        LabeledContent("Erkannt") {
                            HStack(spacing: 4) {
                                ForEach(stacks) { stack in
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
            }

            HStack {
                Button("Abbrechen") { dismiss() }
                Spacer()
                Button("Hinzufügen") {
                    store.add(Project(name: name, path: path, techStacks: stacks))
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.isEmpty || path.isEmpty || isDetectingStack)
            }
        }
        .padding(28)
        .frame(width: 440, height: 240)
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        path = url.path
        name = url.lastPathComponent
        isDetectingStack = true
        let folderPath = url.path
        Task {
            let detected: [TechStack] = await withCheckedContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    continuation.resume(returning: ProjectAnalyzer().detectTechStacks(at: folderPath))
                }
            }
            stacks = detected
            isDetectingStack = false
        }
    }
}
