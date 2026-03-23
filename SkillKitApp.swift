import SwiftUI

// MARK: - FocusedValues for Keyboard Shortcuts

struct SidebarSelectionKey: FocusedValueKey {
    typealias Value = Binding<SidebarItem?>
}

struct RefreshActionKey: FocusedValueKey {
    typealias Value = () -> Void
}

struct AddProjectActionKey: FocusedValueKey {
    typealias Value = () -> Void
}

extension FocusedValues {
    var sidebarSelection: Binding<SidebarItem?>? {
        get { self[SidebarSelectionKey.self] }
        set { self[SidebarSelectionKey.self] = newValue }
    }

    var refreshAction: (() -> Void)? {
        get { self[RefreshActionKey.self] }
        set { self[RefreshActionKey.self] = newValue }
    }

    var addProjectAction: (() -> Void)? {
        get { self[AddProjectActionKey.self] }
        set { self[AddProjectActionKey.self] = newValue }
    }
}

// MARK: - App

@main
struct SkillKitApp: App {
    @State private var store = ProjectStore()
    @State private var skillsService = SkillsService()
    @FocusedValue(\.sidebarSelection) var selection
    @FocusedValue(\.refreshAction) var refreshAction
    @FocusedValue(\.addProjectAction) var addProjectAction

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(skillsService)
        }
        .defaultSize(width: 1100, height: 700)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Projekt hinzufügen") {
                    addProjectAction?()
                }
                .keyboardShortcut("n", modifiers: .command)

                Divider()

                Button("Skills aktualisieren") {
                    refreshAction?()
                }
                .keyboardShortcut("r", modifiers: .command)
            }

            CommandMenu("Navigation") {
                Button("Alle Skills") {
                    selection?.wrappedValue = .allSkills
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("Skills suchen") {
                    selection?.wrappedValue = .search
                }
                .keyboardShortcut("2", modifiers: .command)
            }
        }

        Settings {
            SettingsView()
        }
    }
}
