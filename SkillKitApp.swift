import SwiftUI

@main
struct SkillKitApp: App {
    @State private var store = ProjectStore()
    @State private var skillsService = SkillsService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(skillsService)
        }
        .defaultSize(width: 1100, height: 700)
    }
}
