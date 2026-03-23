import SwiftUI

struct SettingsView: View {
    @AppStorage("skillkit.defaultInstallScope") private var defaultInstallScope = "ask"
    @AppStorage("skillkit.autoRefreshOnActivate") private var autoRefreshOnActivate = true
    @AppStorage("skillkit.showDescriptions") private var showDescriptions = true
    @AppStorage("skillkit.onboardingCompleted") private var onboardingCompleted = false

    var body: some View {
        Form {
            Section("Installation") {
                Picker("Standard-Scope", selection: $defaultInstallScope) {
                    Text("Jedes Mal fragen").tag("ask")
                    Text("Immer global").tag("global")
                }
                .pickerStyle(.radioGroup)
                .help("Legt fest, ob beim Installieren eines Skills der Scope abgefragt oder automatisch global installiert wird.")
            }

            Section("Darstellung") {
                Toggle("Beschreibungen in Skill-Karten anzeigen", isOn: $showDescriptions)
            }

            Section("Verhalten") {
                Toggle("Skills automatisch aktualisieren bei App-Fokus", isOn: $autoRefreshOnActivate)
                    .help("Wenn aktiviert, werden die installierten Skills neu geladen, sobald SkillKit in den Vordergrund kommt.")
            }

            Section("Onboarding") {
                Button("Onboarding-Wizard erneut anzeigen") {
                    onboardingCompleted = false
                }
                .disabled(!onboardingCompleted)
            }
        }
        .formStyle(.grouped)
        .frame(width: 450, height: 300)
        .navigationTitle("Einstellungen")
    }
}
