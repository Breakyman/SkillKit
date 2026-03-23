import SwiftUI

enum SidebarItem: Hashable {
    case allSkills
    case search
    case project(Project)
}

struct ContentView: View {
    @Environment(ProjectStore.self) var store
    @Environment(SkillsService.self) var skillsService
    @AppStorage("skillkit.onboardingCompleted") private var onboardingCompleted = false
    @State private var selection: SidebarItem? = .allSkills
    @State private var showAddProject = false

    var body: some View {
        if onboardingCompleted {
            NavigationSplitView {
                SidebarView(selection: $selection, showAddProject: $showAddProject)
            } detail: {
                switch selection {
                case .allSkills, .none:
                    InstalledSkillsView()
                case .search:
                    SkillSearchView()
                case .project(let project):
                    ProjectDetailView(project: project)
                }
            }
            .focusedSceneValue(\.sidebarSelection, $selection)
            .focusedSceneValue(\.refreshAction) {
                Task { await skillsService.loadInstalled(projects: store.projects) }
            }
            .focusedSceneValue(\.addProjectAction) {
                showAddProject = true
            }
            .sheet(isPresented: $showAddProject) {
                AddProjectView()
            }
        } else {
            OnboardingView()
        }
    }
}
