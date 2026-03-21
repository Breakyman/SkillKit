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

### Umgesetzte Dateien
- `Models/Skill.swift` — `SkillSource`-Enum, `source`-Feld in `InstalledSkill`, `kind`-Property überarbeitet
- `Services/SkillsService.swift` — `loadInstalledNpx()` + `loadInstalledPlugins()` parallel, `parsePlugins()` für `claude plugins list`
- `Views/InstalledSkillsView.swift` — Pfad-Button nur für npx, Versionsanzeige für Plugins, Trash nur für npx

### Verifikation
- `swift-lsp` muss in `InstalledSkillsView` unter "Plugins" erscheinen
- `npx`-Skills bleiben unverändert unter "Skills"
- `claude plugins list` schlägt fehl wenn Claude Code nicht im PATH → graceful degradation (leeres Array, kein Fehler)

---

## Nächste mögliche Schritte

- **Manuelle Tech-Stack-Auswahl**: Benutzer kann erkannte Stacks korrigieren oder ergänzen (Toggle-Grid in `AddProjectView`)
- **Refresh-Geste**: Pull-to-refresh oder automatisches Reload in `InstalledSkillsView` beim App-Aktivieren
- **Skill-Details-Sheet**: Vollständigen `SKILL.md`-Inhalt in einem Sheet anzeigen
- **Offline-Modus**: Gecachte Skill-Suchergebnisse für häufige Queries speichern
