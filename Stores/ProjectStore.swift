import Foundation
import Observation

@MainActor
@Observable
class ProjectStore {
    var projects: [Project] = []

    private let key = "skillkit.projects"

    init() { load() }

    func add(_ project: Project) {
        projects.append(project)
        save()
    }

    func remove(_ project: Project) {
        projects.removeAll { $0.id == project.id }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(projects) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let saved = try? JSONDecoder().decode([Project].self, from: data)
        else { return }
        projects = saved
    }
}
