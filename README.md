# SkillKit

Native macOS-App zur Verwaltung von [Claude Code Skills](https://github.com/anthropics/claude-code) — Skills entdecken, installieren und organisieren, ohne das Terminal öffnen zu müssen.

## Was ist SkillKit?

Claude Code Skills sind wiederverwendbare Anweisungen (`/skill-name`), die Claude Code in bestimmten Aufgaben spezialisieren — z. B. SwiftUI-Reviews, TDD-Workflows oder API-Design. Sie werden via `npx skills` installiert und sind danach als Slash-Commands verfügbar.

SkillKit bietet dafür eine native macOS-Oberfläche: Projekte hinzufügen, passende Skills entdecken, per Klick installieren und den Überblick über alle installierten Skills behalten.

## Features

### Projekte verwalten
- Projektordner per Dateidialog hinzufügen
- Tech-Stack wird automatisch erkannt (Swift/SwiftUI, TypeScript, JavaScript, Python, Go, Rust, Kotlin, C++, PHP)
- Erkennungsgrundlage: `Package.swift`, `tsconfig.json`, `package.json`, `go.mod`, `Cargo.toml`, `build.gradle`, `CMakeLists.txt`, `composer.json`, `.xcodeproj` sowie Dateiendungen `.swift`, `.ts`, `.tsx`, `.rs`, `.kt`, `.py`, `.go`, `.cpp`, `.php` u. a.
- Verlinkte Projekte werden beim Laden auf projektlokale Skills und Custom Commands gescannt

### Skills entdecken
- Pro Projekt werden passende Skills, Agents und Plugins parallel gesucht (`npx skills find`)
- Empfehlungen sind nach Tech-Stack kuratiert und mit Begründung versehen
- Sortierung nach Installationszahl (populärste Skills zuerst)
- Skills werden in drei Kategorien gruppiert: **Skills**, **Agents**, **Plugins**

### Skills suchen
- Freie Suche nach Name oder Anforderung (z. B. "testing", "API Design", "KI")
- Direktimport via GitHub-URL oder Link auf eine `SKILL.md`-Datei
- Sofortfilterung bereits installierter Skills — kein Netzwerk nötig
- Suchergebnisse werden in "Passend für deine Projekte" und "Weitere Ergebnisse" unterteilt

### Skills installieren & deinstallieren
- Dropdown-Button wählt zwischen **Global** (`npx skills add ... -g -y`) und **projektlokal** (`cd <projekt> && npx skills add ... -y`)
- Deinstallation direkt aus der installierten Skills-Ansicht — global, projektlokal und Claude-Plugins
- Install-Befehl und Aufruf-Befehl (`/skill-name`) per Klick in die Zwischenablage kopieren

### Installierte Skills verwalten
- Vollständige Übersicht aus **vier Quellen**, parallel geladen und nach Kategorie gruppiert:

| Quelle | Anzeige |
|--------|---------|
| Globale npx Skills (`~/.agents/skills/`) | Kategorie aus CLI, Dateisystempfad, Trash-Button |
| Claude Plugins (`claude plugins list`) | Kategorie "Plugins", Dateisystempfad, Trash-Button (`claude plugins uninstall`) |
| Projektlokale npx Skills (`npx skills list --json` im Projekt) | Kategorie = Projektname, absoluter Pfad, Finder-Button |
| Custom Commands (`.claude/commands/*.md` im Projekt) | Kategorie = Projektname, Finder-Button |

- Deinstallation aus der Projektansicht: Dropdown pro Installationsort (Global / Projektname)
- Plugin-Beschreibungen aus lokalem Cache (`~/.claude/plugins/cache/.../plugin.json`) — kein Netzwerkzugriff
- Beschreibungen aus `SKILL.md`-Frontmatter (`description:`) oder `~/.agents/.skill-lock.json`
- GitHub-Link direkt aus der App öffnen
- Graceful degradation: fehlendes `claude`-Binary oder leere Projektordner führen zu keinem Fehler

## Architektur

```
SkillKit/
├── SkillKitApp.swift          # App-Einstiegspunkt, @Observable-Umgebung
├── Models/
│   ├── Project.swift          # Projekt-Datenmodell
│   ├── Skill.swift            # Skill, InstalledSkill, SkillKind, SkillSource
│   └── TechStack.swift        # Enum mit Erkennungslogik & kuratierten Empfehlungen
├── Services/
│   ├── SkillsService.swift    # CLI-Kommunikation, Parsing, GitHub-Enrichment
│   ├── ShellService.swift     # Async Shell-Ausführung via Process
│   └── ProjectAnalyzer.swift  # Tech-Stack-Erkennung aus Verzeichnisinhalten
├── Stores/
│   └── ProjectStore.swift     # Projektverwaltung mit UserDefaults-Persistenz
└── Views/
    ├── ContentView.swift       # Hauptlayout (NavigationSplitView)
    ├── SidebarView.swift       # Projekt- und Navigationsleiste
    ├── ProjectDetailView.swift # Skill-Empfehlungen pro Projekt
    ├── SkillSearchView.swift   # Globale Skill-Suche
    ├── InstalledSkillsView.swift
    ├── SkillCardView.swift
    ├── ProjectRowView.swift
    └── AddProjectView.swift
```

**State Management:** `@MainActor`-isolierte `@Observable`-Klassen mit `@Environment`-Injection — kein separates ViewModel-Layer nötig.

## Voraussetzungen

- macOS 14 Sonoma oder neuer
- Xcode 16 oder neuer
- Node.js + npx (für `npx skills`)
- Claude Code CLI optional (für `claude plugins list`)

## Setup

### 1. Xcode-Projekt öffnen

```
SkillKit.xcodeproj
```

### 2. App Sandbox deaktivieren

Die App führt Shell-Befehle aus (`npx skills`). Die Sandbox muss deaktiviert sein:

1. Projekt in der Seitenleiste anklicken
2. Target **SkillKit** > **Signing & Capabilities**
3. **App Sandbox** entfernen (auf `-` klicken)

### 3. Starten

`Cmd+R`

## Deployment Target

**macOS 14.0 (Sonoma)**
