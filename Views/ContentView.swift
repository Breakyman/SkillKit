import SwiftUI

enum SidebarItem: Hashable {
    case allSkills
    case search
    case project(Project)
}

struct ContentView: View {
    @Environment(ProjectStore.self) var store
    @Environment(SkillsService.self) var skillsService
    @State private var selection: SidebarItem? = .allSkills

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selection)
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
    }
}
