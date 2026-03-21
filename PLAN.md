# Plan: SkillKit

## Phase 1 — UI-Modernisierung ✅

Alle Views auf modernes macOS-Design gebracht: Karten mit Schatten & Hover-Effekt, native Sidebar mit Source-List-Stil, `navigationTitle`/`navigationSubtitle`, `.searchable`, Toolbar-Actions, SkillKind-Badges, kollabierbare Kategorien mit Akzentstreifen, Stat-Pills.

**Umgesetzte Dateien:**
- `Views/SkillCardView.swift` — Karten mit Shadow, Hover, Popularity-Badge, CommandRow
- `Views/SidebarView.swift` — `List(selection:)`, `.sidebar`, SwipeActions, Badge
- `Views/ProjectDetailView.swift` — Header, Tech-Stack-Badges mit Stroke, `.searchable`
- `Views/InstalledSkillsView.swift` — CollapseSections, SkillKind-Gruppen, Stat-Pills in Toolbar
- `Views/ProjectRowView.swift` — Folder-Icon, Gewichtung, Stack-Badges
- `Views/AddProjectView.swift` — Modernes Sheet, Spinner, `.borderedProminent`

---

## Phase 2 — Code-Qualität & Bugfixes ✅

Vollständige Qualitätsprüfung und Behebung aller gefundenen Bugs.

### Sicherheit
- **Command Injection behoben** (`SkillsService`): `packageId`, `name` und `query` werden jetzt via `shellEscape(_:)` mit Single-Quote-Escaping in Shell-Commands eingebettet — verhindert Injection aus manipulierten CLI-Responses oder Benutzereingaben.

### Concurrency & Thread-Safety
- **`@MainActor`** auf `SkillsService` und `ProjectStore`: `@Observable`-Properties werden korrekt auf dem Main Actor mutiert — vermeidet Data Races in Swift 6.
- **Blocking I/O entfernt** (`AddProjectView`): `detectTechStacks` läuft jetzt via `DispatchQueue.global` + `withCheckedContinuation` auf einem Background-Thread statt auf dem Main Actor.

### Korrektheit
- **Exit-Code-Prüfung** (`ShellService`): `terminationStatus != 0` wirft jetzt `ShellError.commandFailed` mit dem stderr-Output — fehlschlagende Commands werden nicht mehr als Erfolg behandelt.
- **`Project.id`**: `var id = UUID()` → `let id: UUID` mit explizitem `init` — Codable dekodiert die gespeicherte ID korrekt statt bei jedem Laden eine neue zu generieren.
- **State-Reset-Reihenfolge** (`ProjectDetailView`): `hasDiscovered` und `discoveredByKind` werden vor `loadRecommended()` zurückgesetzt — kein kurzzeitiges Anzeigen veralteter Discovery-Daten beim Projektwechsel.

### Verhalten
- **`expandedCategories`-Bug** (`InstalledSkillsView`): Nach Install/Uninstall werden nur neue Kategorien aufgeklappt (`formUnion`) — manuell zugeklappte Kategorien bleiben erhalten.
- **Variable Shadowing** (`SkillsService.parseInstalled`): Inneres `raw` umbenannt zu `line` — kein versehentliches Verdecken des Funktionsparameters.

### Erkennungslogik
- **`ProjectAnalyzer`** erkennt jetzt zusätzlich `.swift`, `.ts`, `.tsx`, `.rs` Dateien direkt (nicht nur Konfigurationsdateien).

### Code-Hygiene
- Doppelter Markdown-Parser konsolidiert: `readSkillDescription` delegiert an `extractDescriptionFromMarkdown`.
- `SkillsGridView.swift` und `InstalledSkillRowView.swift` (toter Code) entfernt — aus Dateisystem und `project.pbxproj`.
- `SidebarView`: `count > 0` → `!isEmpty`.

---

## Phase 3 — Plugin-Erkennung ✅

SkillKit liest aktuell nur `npx skills list -g` → `~/.agents/skills/`. Zwei weitere Quellen bleiben unsichtbar:

### Hintergrund: drei Quellen

| Quelle | CLI | Pfad | Status |
|--------|-----|------|--------|
| npx skills | `npx skills list -g` | `~/.agents/skills/` | ✅ implementiert |
| Claude Plugins | `claude plugins list` | `~/.claude/plugins/cache/` | ✅ implementiert |
| Eingebaute Skills | — (kein Dateipfad) | hardcoded in Claude Code | — nicht auffindbar |

Die 5 eingebauten Skills (`update-config`, `keybindings-help`, `simplify`, `loop`, `claude-api`) sind im Claude-Code-Binary eingebaut und können nicht per Dateisystem oder CLI ermittelt werden.

### Umsetzung

#### 1. `InstalledSkill` — Quelle unterscheiden (`Models/Skill.swift`)
- Neues Feld `source: SkillSource` hinzufügen:
  ```swift
  enum SkillSource { case npx, claudePlugin }
  ```

#### 2. `SkillsService` — `claude plugins list` parsen (`Services/SkillsService.swift`)
- Neue Methode `loadInstalledPlugins() async` analog zu `loadInstalled()`:
  - Shell-Befehl: `claude plugins list 2>&1`
  - Parsen: Zeilen mit `❯ name@registry`, `Version:`, `Status:` extrahieren
  - Ergebnis: `InstalledSkill`-Array mit `source: .claudePlugin`
- `loadInstalled()` ruft beide Methoden parallel auf (`async let`) und merged das Ergebnis

#### 3. `InstalledSkillsView` — Plugins sichtbar machen (`Views/InstalledSkillsView.swift`)
- `byKind`-Gruppierung bleibt unverändert — `.plugin`-Kind greift für `claude plugins`-Einträge
- `InstalledSkillCard`: bei `source == .claudePlugin` statt Pfad die Version + Scope anzeigen

### Bugfix: `claude` nicht im App-PATH
- **Problem:** macOS GUI-Apps erben nicht das vollständige Login-Shell-Profil. `claude` liegt in `~/.local/bin`, das im ShellService-PATH fehlte → `claude plugins list` schlug lautlos fehl (exit 127, `try?` schluckte den Fehler).
- **Fix:** `ShellService.swift` — `~/.local/bin` hart in den PATH-Export eingebaut: `export PATH="…:\(home)/.local/bin:$PATH"`

### Umgesetzte Dateien
- `Models/Skill.swift` — `SkillSource`-Enum (`npx`, `claudePlugin`), `source`-Feld in `InstalledSkill`, `kind` via `switch`
- `Services/SkillsService.swift` — `loadInstalledNpx()` + `loadInstalledPlugins()` parallel, `parsePlugins()` für `claude plugins list`
- `Services/ShellService.swift` — `~/.local/bin` in PATH-Export ergänzt
- `Views/InstalledSkillsView.swift` — Pfad-Button nur für npx, Versionsanzeige für Plugins, Trash nur für npx

### Verifikation
- `swift-lsp` erscheint in `InstalledSkillsView` unter "Plugins · User" ✅
- `npx`-Skills bleiben unverändert unter "Skills" ✅
- `claude plugins list` schlägt fehl wenn Claude Code nicht im PATH → graceful degradation (leeres Array) ✅

---

## Phase 4 — Projektlokale Skill-Erkennung ✅

SkillKit erkennt jetzt nicht nur globale Skills, sondern scannt auch alle verlinkten Projekte.

### Erkannte Quellen (vollständig)

| Quelle | Pfad | SkillSource |
|--------|------|-------------|
| Globale npx Skills | `~/.agents/skills/` | `.npx` |
| Claude Plugins | `claude plugins list` | `.claudePlugin` |
| Projektlokale npx Skills | `<projekt>/.agents/skills/` | `.npx` |
| Custom Commands | `<projekt>/.claude/commands/*.md` | `.projectCommand` |
| Eingebaute Skills | hardcoded in Claude Code | — nicht auffindbar |

### Umsetzung

#### `Models/Skill.swift`
- `SkillSource` um `case projectCommand` erweitert
- `InstalledSkill.kind`: `switch` über alle drei Quellen — `.projectCommand` → immer `.skill`

#### `Services/SkillsService.swift`
- `lastProjects: [Project]` gespeichert — damit `install()`/`uninstall()` dieselben Projekte re-scannen
- `loadInstalled(projects: [Project]? = nil)` — optionaler Parameter, speichert in `lastProjects`
- `loadProjectSkills(_ projects:)` — parallel über alle Projekte via `withTaskGroup`
- `loadSkillsForProject(_ project:)` — zwei Scans pro Projekt:
  1. `npx skills list` im Projektordner → projektlokale npx Skills (Kategorie = Projektname)
  2. `FileManager.contentsOfDirectory` auf `.claude/commands/` → `.md`-Dateien als `projectCommand`

#### `Views/InstalledSkillsView.swift`
- `@Environment(ProjectStore.self)` hinzugefügt
- Beide `loadInstalled()`-Aufrufe übergeben `store.projects`
- Pfad-Button (Finder öffnen) auch für `.projectCommand` aktiv; Trash nur für `.npx`

### Umgesetzte Dateien
- `Models/Skill.swift`
- `Services/SkillsService.swift`
- `Views/InstalledSkillsView.swift`

---

---

## Phase 5 — Bugfixes & UX-Verbesserungen ✅

### Projekt entfernen
- **Kontextmenü in `SidebarView`**: Rechtsklick auf ein Projekt zeigt "Projekt entfernen" — SwipeActions funktionieren auf macOS nicht per Maus, Kontextmenü ist die native Alternative.

### Parse-Fix: "Agents:" als falscher Skill
- **`parseInstalled()`**: `Agents:`-Zeilen mit 2-Leerzeichen-Einrückung wurden als Skill geparst (Name: "Agents:", Pfad: "claude"). Fix: `guard !name.hasSuffix(":")` überspringt Metadaten-Zeilen; Look-ahead prüft jetzt 2- und 4-Space-Einrückung.

### Skill global oder projektlokal installieren (Projektansicht)
- **`ProjectDetailView`**: `matchingProjects: [project]` wird jetzt an alle Skill-Karten übergeben (Empfohlen, Weitere, Netz-Discovery). Dadurch zeigt der Install-Button ein Dropdown mit "Global installieren" / "In \<Projekt\>".

### Plugin-Beschreibungen aus Cache
- **`parsePlugins()`**: Liest `~/.claude/plugins/cache/<registry>/<name>/<version>/.claude-plugin/plugin.json` und extrahiert `description` — kein Netzwerkzugriff nötig.

### Deinstallieren: global, projektlokal, Plugin
- **`InstalledSkill.id`**: Jetzt eindeutig per Installation (`npx_<name>_<path>`), verhindert ID-Kollisionen bei global + projektlokal installiertem gleichen Skill.
- **`InstalledSkill.isGlobalInstall` / `locationLabel`**: Erkennt anhand des Pfads ob global (`~/.agents/`) oder projektlokal.
- **`uninstall()`**: Switch über `source` — `.npx` global/projektlokal mit korrektem CLI-Befehl, `.claudePlugin` mit `claude plugins uninstall <name>`, `.projectCommand` no-op.
- **`InstalledSkillCard`**: Trash-Button und Bestätigungsdialog auch für `.claudePlugin`; Meldung weist auf notwendigen Claude-Code-Neustart hin.
- **`SkillCardView`**: "Installiert"-Badge wird zu Dropdown-Menü — zeigt pro Installationsort "Aus \<Global/Projekt\> entfernen".

### Pfadanzeige überall
- **`SkillCardView`**: Zeigt für jeden `InstalledSkill`-Eintrag (global + projektlokal) einen klickbaren Finder-Pfad unterhalb der Beschreibung.
- **`InstalledSkillCard` (Plugin)**: `path` speichert jetzt den echten Dateisystempfad (`~/.claude/plugins/cache/…`) statt nur den Versionsstring — Finder-Button öffnet das Plugin-Verzeichnis.

### Projektlokale Skills: JSON-Parsing statt Text-Parsing
- **`loadSkillsForProject()`**: Nutzt `npx skills list --json` statt Textparsing — liefert absolute Pfade direkt, kein Einrückungsformat-Problem mehr. `JSONValue`-Helper-Enum für dynamisches Decodieren.
- **Hintergrund**: `npx skills list` (projekt) gibt Skills ohne Einrückung aus; `parseInstalled()` (für globales Format mit 2-Space-Indent) hat alle projektlokalen Skills als Kategorie-Header fehlinterpretiert.

### Umgesetzte Dateien
- `Models/Skill.swift`
- `Services/SkillsService.swift`
- `Services/ShellService.swift`
- `Views/SidebarView.swift`
- `Views/ProjectDetailView.swift`
- `Views/InstalledSkillsView.swift`
- `Views/SkillCardView.swift`

---

## Nächste mögliche Schritte

- **Manuelle Tech-Stack-Auswahl**: Benutzer kann erkannte Stacks korrigieren oder ergänzen (Toggle-Grid in `AddProjectView`)
- **Refresh-Geste**: automatisches Reload in `InstalledSkillsView` beim App-Aktivieren (`NSWorkspace.didActivateApplicationNotification`)
- **Skill-Details-Sheet**: Vollständigen `SKILL.md`-Inhalt in einem Sheet anzeigen
- **Offline-Modus**: Gecachte Skill-Suchergebnisse für häufige Queries speichern
- **Deduplication**: Projektlokale Skills die bereits global installiert sind, zusammenführen statt doppelt anzeigen
