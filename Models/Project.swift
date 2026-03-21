import Foundation

struct Project: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var path: String
    var techStacks: [TechStack]
    var addedAt: Date

    init(id: UUID = UUID(), name: String, path: String, techStacks: [TechStack], addedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.path = path
        self.techStacks = techStacks
        self.addedAt = addedAt
    }

    var displayPath: String {
        path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
    }

    static func == (lhs: Project, rhs: Project) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
