import SwiftUI

struct SidebarView: View {
    @Environment(ProjectStore.self) var store
    @Environment(SkillsService.self) var skillsService
    @Binding var selection: SidebarItem?
    @State private var showAddProject = false

    var body: some View {
        List(selection: $selection) {
            Section("Übersicht") {
                HStack {
                    Label("Globale Skills", systemImage: "checkmark.seal.fill")
                    Spacer()
                    if !skillsService.installedSkills.isEmpty {
                        Text("\(skillsService.installedSkills.count)")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(.green.opacity(0.18))
                            .foregroundStyle(.green)
                            .clipShape(Capsule())
                    }
                }
                .tag(SidebarItem.allSkills)

                Label("Skills suchen", systemImage: "magnifyingglass")
                    .tag(SidebarItem.search)
            }

            Section("Projekte") {
                ForEach(store.projects) { project in
                    ProjectRowView(project: project)
                        .tag(SidebarItem.project(project))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.remove(project)
                                if selection == .project(project) {
                                    selection = .allSkills
                                }
                            } label: {
                                Label("Entfernen", systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                store.remove(project)
                                if selection == .project(project) {
                                    selection = .allSkills
                                }
                            } label: {
                                Label("Projekt entfernen", systemImage: "trash")
                            }
                        }
                }

                if store.projects.isEmpty {
                    Label("Noch kein Projekt", systemImage: "folder.badge.plus")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .padding(.vertical, 6)
                        .listRowSeparator(.hidden)
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("SkillKit")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddProject = true
                } label: {
                    Label("Projekt hinzufügen", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddProject) {
            AddProjectView()
        }
    }
}
