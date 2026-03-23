# SkillKit — Umfassender Verbesserungsplan (Phase 6–10)

## Context

SkillKit ist eine native macOS-App (SwiftUI, macOS 15.7) zum Verwalten von Claude Code Skills, Agents und Plugins. 5 Phasen wurden abgeschlossen (UI-Modernisierung, Code-Qualität, Plugin-Erkennung, projektlokale Skills, Bugfixes). Die App ist funktional, hat aber Defizite bei Error-Handling, Tests, Benutzerführung und fortgeschrittenen Features. Dieser Plan adressiert alle identifizierten Problembereiche systematisch.

---

## Phase 6 — Robustheit & Fehlerbehandlung

**Ziel:** Stille Fehler eliminieren, Benutzer-Feedback verbessern, Code-Duplikation reduzieren.

### 6.1 Strukturiertes Error-Handling in SkillsService
**Datei:** `Services/SkillsService.swift`

- Neues Property `lastErrors: [SkillsError]` einführen mit typisierten Fehlern:
  ```swift
  enum SkillsError: Identifiable {
      case npxListFailed(String), pluginListFailed(String),
           projectScanFailed(String, String), uninstallFailed(String, String)
  }
  ```
- `loadInstalledNpx()` (Z.93), `loadInstalledPlugins()` (Z.110): `try?` → `do/catch`, bei Fehler `lastErrors.append(...)`, weiterhin `[]` zurückgeben (graceful degradation bleibt)
- `uninstall()` (Z.169): `try?` → `do/catch` mit `uninstallError`-Feedback
- Dateilese-Operationen (`readSkillLock`, `readPluginDescription`, etc.) bleiben bei `try?` — dort ist es korrekt

### 6.2 Toast/Banner-System
**Neue Datei:** `Views/ToastView.swift` (~60 Zeilen)

- Wiederverwendbarer Toast-Overlay via `.overlay(alignment: .bottom)`
- Zeigt Erfolg/Fehler bei Installation, Deinstallation, Refresh
- Auto-Dismiss nach 4 Sekunden
- Integration in `InstalledSkillsView`, `SkillCardView`, `InstalledSkillCard`

### 6.3 CopyButton konsolidieren
**Neue Datei:** `Utilities/CopyButton.swift` (~30 Zeilen)

- Identische NSPasteboard-Logik + `copied`-State aus `InstalledSkillCard` (Z.256-263) und `CommandRow` (Z.264-270) extrahieren
- Wiederverwendbarer `CopyButton(text:)` View mit eingebautem Feedback-State

---

## Phase 7 — Settings & Keyboard Shortcuts

**Ziel:** Preferences-Fenster, Tastenkürzel, Auto-Refresh.

### 7.1 Settings-View
**Neue Datei:** `Views/SettingsView.swift` (~120 Zeilen)
**Änderung:** `SkillKitApp.swift` — `Settings { SettingsView() }` hinzufügen

Einstellungen (via `@AppStorage`):
- `defaultInstallScope` — "global" / "ask" (Standard: "ask")
- `autoRefreshOnActivate` — Skills neu laden bei Fenster-Fokus (Standard: true)
- `showDescriptions` — Beschreibungen in Karten anzeigen (Standard: true)

### 7.2 Keyboard Shortcuts
**Änderung:** `SkillKitApp.swift` — `.commands { }` Block hinzufügen

| Shortcut | Aktion |
|----------|--------|
| `Cmd+1` | Globale Skills |
| `Cmd+2` | Skills suchen |
| `Cmd+N` | Projekt hinzufügen |
| `Cmd+R` | Skills aktualisieren |

### 7.3 Auto-Refresh bei App-Aktivierung
**Änderung:** `InstalledSkillsView.swift`

```swift
.onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
    Task { await skillsService.loadInstalled(projects: store.projects) }
}
```

---

## Phase 8 — Onboarding & UI-Polish

**Ziel:** Neue Benutzer abfangen, Sidebar-Label korrigieren, View-State aufräumen.

### 8.1 Onboarding-View
**Neue Datei:** `Views/OnboardingView.swift` (~150 Zeilen)
**Änderung:** `ContentView.swift` — Onboarding-Gate vor NavigationSplitView

Ablauf:
1. Willkommen + Kurzerklärung
2. Voraussetzungen prüfen (`npx` verfügbar? `claude` verfügbar?)
3. Erstes Projekt hinzufügen (Ordner-Picker + Tech-Stack-Erkennung)
4. Top-3 Skill-Empfehlungen mit "Alle installieren"-Button

Gesteuert via `@AppStorage("skillkit.onboardingCompleted")`

### 8.2 Sidebar-Badge korrigieren
**Datei:** `SidebarView.swift` (Z.13)

Label "Globale Skills" → "Alle Skills" (da Badge ALLE Skills zählt, nicht nur globale)

### 8.3 DiscoveryState-Enum
**Datei:** `ProjectDetailView.swift`

`hasDiscovered: Bool` + `isDiscovering: Bool` → ein `enum DiscoveryState { case idle, loading, completed }` für klarere Semantik (unterscheidet "noch nicht gesucht" von "gesucht, nichts gefunden")

---

## Phase 9 — Refactoring & Tests

**Ziel:** SkillsService aufteilen, Parser testbar machen, Such-Caching, Unit Tests.

### 9.1 Parser extrahieren
**Neue Datei:** `Services/SkillParser.swift` (~120 Zeilen)

Reine Funktionen aus `SkillsService` extrahieren:
- `parseSkills(_:)`, `parseInstalled(_:)`, `parsePlugins(_:)`, `stripANSI(_:)`
- Als `struct SkillParser` mit `static func` — kein `@MainActor`, perfekt testbar

### 9.2 Beschreibungs-Enrichment extrahieren
**Neue Datei:** `Services/DescriptionEnricher.swift` (~130 Zeilen)

- `enrichDescriptions(_:)`, `fetchDescriptionFromURL(_:)`, `fetchDescriptionFromPackageId(_:)`
- `extractDescriptionFromMarkdown(_:)`, `readSkillDescription(from:)`, `readSkillLock()`
- `readPluginDescription(name:registry:version:)`

`SkillsService.swift` reduziert sich von 562 auf ~250 Zeilen.

### 9.3 Such-Caching
**Datei:** `SkillsService.swift`

```swift
private var searchCache: [String: (skills: [Skill], timestamp: Date)] = [:]
private let cacheDuration: TimeInterval = 300 // 5 Minuten
```

Netz-Suchen werden 5 Minuten gecacht. Cache wird bei `loadInstalled()` invalidiert.

### 9.4 Unit Tests
**Neue Datei:** `SkillKitTests/SkillParserTests.swift` (~150 Zeilen)

Testbare Funktionen:
- `parseSkills()` — Standard-Output, leerer Output, ANSI-Codes
- `parseInstalled()` — Kategorien, Einrückungen, "Agents:"-Zeilen
- `parsePlugins()` — `claude plugins list` Format
- `installCount` Parsing — "2.9K"→2900, "1.5M"→1500000
- `shellEscape()` — Sonderzeichen, Quotes
- `extractDescriptionFromMarkdown()` — Frontmatter und Fallback

---

## Phase 10 — Neue Features

**Ziel:** Favoriten, Bulk-Install, Export/Import, App-Icon, Menu Bar.

### 10.1 Favoriten
- `ProjectStore.swift`: `favoriteSkillNames: Set<String>` mit `@AppStorage`
- `InstalledSkillsView.swift`: Favoriten-Section über Kind-Gruppen, Stern-Button in Karten
- `SidebarView.swift`: "Favoriten" Sidebar-Eintrag

### 10.2 Bulk-Installation
- `ProjectDetailView.swift`, `SkillSearchView.swift`: Multi-Selection mit "X Skills installieren"-Button
- Parallele Installation via `withTaskGroup`

### 10.3 Export/Import
**Neue Datei:** `Services/ExportService.swift` (~80 Zeilen)
- JSON-Export via `NSSavePanel`, Import via `NSOpenPanel`
- Toolbar-Integration in `InstalledSkillsView`

### 10.4 App-Icon
- `Assets.xcassets/AppIcon.appiconset` erstellen

### 10.5 Menu Bar Item (optional)
**Neue Datei:** `Views/MenuBarView.swift` (~100 Zeilen)
- `MenuBarExtra` in `SkillKitApp.swift`
- Quick-Access zu Slash-Commands, Skill-Übersicht

---

## Priorisierung

| Phase | Impact | Aufwand | Abhängigkeiten |
|-------|--------|---------|----------------|
| **6 — Robustheit** | Hoch | Mittel | Keine |
| **7 — Settings** | Hoch | Mittel | Keine |
| **8 — Onboarding** | Mittel-Hoch | Mittel | Keine |
| **9 — Refactoring** | Mittel | Mittel-Hoch | Phase 6 (Error-Typen) |
| **10 — Features** | Mittel | Hoch | Phase 7, 9 |

Phase 6 + 7 können parallel umgesetzt werden. Phase 8 ist unabhängig. Phase 9 baut auf Phase 6 auf. Phase 10 ist inkrementell (jedes Feature eigenständig).

---

## Neue Dateien (Übersicht)

| Neue Datei | Phase | Zeilen (ca.) |
|-----------|-------|-------------|
| `Utilities/CopyButton.swift` | 6 | 30 |
| `Views/ToastView.swift` | 6 | 60 |
| `Views/SettingsView.swift` | 7 | 120 |
| `Views/OnboardingView.swift` | 8 | 150 |
| `Services/SkillParser.swift` | 9 | 120 |
| `Services/DescriptionEnricher.swift` | 9 | 130 |
| `SkillKitTests/SkillParserTests.swift` | 9 | 150 |
| `Services/ExportService.swift` | 10 | 80 |
| `Views/MenuBarView.swift` | 10 | 100 |

## Verifikation (nach jeder Phase)

1. **Build** — `Cmd+B` in Xcode, keine Warnings
2. **Run** — App starten, alle Screens durchklicken
3. **Fehlerfall testen** — npx nicht im PATH → Fehler-Banner statt stille Leerseite
4. **Install/Uninstall** — Skill installieren und deinstallieren, Feedback prüfen
5. **Ab Phase 9** — `Cmd+U` für Unit Tests, alle grün
