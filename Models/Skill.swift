import Foundation

// MARK: - Static Skill Descriptions

/// Statische Beschreibungen für bekannte Skills — Fallback wenn die CLI keine Beschreibung liefert.
private let knownSkillDescriptions: [String: String] = [
    // Swift / SwiftUI
    "swiftui-pro":                  "Schreiben, Reviewen und Verbessern von SwiftUI-Code nach Best Practices für State Management, View-Komposition und Performance auf iOS/macOS.",
    "swiftui-expert-skill":         "Umfassendes SwiftUI-Review für Best Practices, moderne APIs, Wartbarkeit und Performance. Ideal für neue Features, Refactoring und iOS 26 Liquid Glass.",
    "swiftui-performance-audit":    "Performance-Audit für SwiftUI-Apps — analysiert Rendering-Bottlenecks, überflüssige View-Rebuilds und optimiert die Ansichtshierarchie.",
    "swiftui-liquid-glass":         "Liquid Glass Effekte und Komponenten für SwiftUI — vorgefertigte Modifier und Views für das iOS 26 Glasmorphism-Design-System.",
    "swiftui-ui-patterns":          "Bewährte UI-Patterns für SwiftUI — wiederverwendbare Komponenten, Layouts und Interaktionsmuster für moderne iOS/macOS-Apps.",
    "rivetkit-client-swiftui":      "RivetKit SwiftUI-Client — Echtzeit-Kommunikation, Live-State-Synchronisation und WebSocket-Verbindungen in iOS/macOS-Apps.",
    "swift-concurrency-6-2":        "Swift 6.2 Approachable Concurrency — single-threaded by default, @concurrent für Background-Tasks, isolierte Conformances für Main-Actor-Typen.",
    "swift-actor-persistence":      "Thread-sichere Datenpersistenz in Swift mit Actors — eliminiert Data Races durch In-Memory-Cache mit filebasiertem Backup.",
    "liquid-glass-design":          "iOS 26 Liquid Glass Design System — dynamisches Glas-Material mit Blur, Reflection und interaktivem Morphing für SwiftUI, UIKit und WidgetKit.",
    "foundation-models-on-device":  "Apple FoundationModels für On-device LLM — Text-Generierung, Guided Generation mit @Generable, Tool Calling und Snapshot Streaming (iOS 26+).",
    "swift-protocol-di-testing":    "Protokoll-basiertes Dependency Injection für testbaren Swift-Code — Mock-Filesystem, Netzwerk und externe APIs mit Swift Testing.",
    "swiftui-patterns":             "SwiftUI Architektur-Patterns, State Management mit @Observable, View-Komposition, Navigation und Performance-Optimierung.",
    // TypeScript / JavaScript / React
    "coding-standards":          "Universelle Best Practices und Patterns für TypeScript, JavaScript, React und Node.js.",
    "frontend-patterns":         "React, Next.js, State Management, Performance-Optimierung und moderne UI Best Practices.",
    "frontend-design":           "Hochwertige Frontend-Interfaces für Webseiten, Dashboards, React-Komponenten und Landing Pages.",
    "frontend-slides":           "Animationsreiche HTML-Präsentationen erstellen oder PowerPoint/PPTX-Dateien ins Web konvertieren.",
    "api-design":                "REST API Design — Resource Naming, Status Codes, Pagination, Versionierung und Rate Limiting.",
    "e2e-testing":               "Playwright E2E Tests, Page Object Model, CI/CD-Integration und Strategien für zuverlässige Tests.",
    "backend-patterns":          "Backend-Architektur für Node.js, Express und Next.js — API Design, Datenbankoptimierung und Server-Patterns.",
    "mcp-server-patterns":       "MCP Server mit Node/TypeScript SDK — Tools, Resources, Prompts, Zod-Validation, stdio vs. Streamable HTTP.",
    // Python
    "python-patterns": "Pythonische Idiome, PEP 8, Type Hints und Best Practices für wartbare Python-Anwendungen.",
    "python-testing":  "Python Testing mit pytest — TDD, Fixtures, Mocking, Parametrisierung und Coverage.",
    "python-review":   "Python Code Review für PEP 8, Type Hints, Sicherheit und pythonische Idiome.",
    // Database
    "postgres-patterns":    "PostgreSQL Query-Optimierung, Schema-Design, Indexierung und Sicherheit nach Supabase Best Practices.",
    "database-migrations":  "Datenbank-Migrationsmuster für Schema-Änderungen, Rollbacks und Zero-Downtime-Deployments (Prisma, Drizzle, Django, TypeORM).",
    // Go
    "go-review": "Go Code Review für idiomatische Patterns, Concurrency-Sicherheit und Error Handling.",
    "go-test":   "TDD für Go — Table-driven Tests, 80%+ Coverage mit go test -cover.",
    "go-build":  "Go Build-Fehler, go vet Warnings und Linter-Probleme inkrementell lösen.",
    // Rust
    "rust-review": "Rust Code Review für Ownership, Lifetimes, Error Handling und Unsafe Usage.",
    "rust-test":   "TDD für Rust — Tests zuerst, dann implementieren. 80%+ Coverage mit cargo-llvm-cov.",
    "rust-build":  "Rust Build-Fehler, Borrow-Checker-Probleme und Dependency-Probleme lösen.",
    // Kotlin
    "kotlin-review": "Kotlin Code Review für idiomatische Patterns, Null Safety und Coroutine-Sicherheit.",
    "kotlin-test":   "TDD für Kotlin — Kotest Tests, dann implementieren. 80%+ Coverage mit Kover.",
    "kotlin-build":  "Kotlin/Gradle Build-Fehler und Dependency-Probleme lösen.",
    "gradle-build":  "Gradle Build-Fehler für Android und KMP Projekte beheben.",
    // C++
    "cpp-review": "C++ Code Review für Memory Safety, modernes C++ (C++20/23) und Concurrency.",
    "cpp-test":   "TDD für C++ mit GoogleTest. Coverage mit gcov/lcov.",
    "cpp-build":  "C++ Build-Fehler, CMake-Probleme und Linker-Fehler lösen.",
    // Testing & Quality
    "test-driven-development": "TDD-Workflow erzwingen — Tests zuerst schreiben (RED), minimale Implementierung (GREEN), Refactoring (IMPROVE). 80%+ Coverage.",
    "tdd-workflow":            "TDD bei neuen Features, Bugfixes und Refactoring — Unit, Integration und E2E Tests mit 80%+ Coverage.",
    "ai-regression-testing":  "Regressionstests für KI-assistierte Entwicklung — Sandbox-API-Tests, automatisierte Bug-Checks und Patterns für KI-Blind-Spots.",
    "verification-loop":      "Umfassendes Verifikationssystem für Claude Code Sessions — automatische Prüfungen nach jeder Änderung.",
    "plankton-code-quality":  "Write-time Code-Qualität mit Plankton — Auto-Formatierung, Linting und KI-gestützte Fixes bei jedem Datei-Edit via Hooks.",
    // UI/UX
    "ui-ux-pro-max": "UI/UX Design-Intelligenz — Planung, Aufbau, Review und Verbesserung von UI-Code. Stile: Editorial, Minimalismus, Dark Mode, Responsive.",
    // AI & Learning
    "find-skills":        "Hilft dabei, neue Agent-Skills zu entdecken und zu installieren wenn du nach Funktionalität suchst.",
    "continuous-learning": "Wiederverwendbare Patterns automatisch aus Claude Code Sessions extrahieren und als Skills speichern.",
    "iterative-retrieval": "Pattern für progressive Kontext-Verfeinerung — löst das Subagent-Kontext-Problem durch schrittweise Abfragerefinement.",
    "strategic-compact":   "Empfiehlt manuelle Kontext-Komprimierung zu logischen Intervallen statt willkürlicher Auto-Komprimierung.",
    // GDPR / Compliance
    "gdpr-dsgvo-expert": "Senior GDPR/DSGVO-Experte — Datenschutz-Compliance, Privacy Impact Assessments, Audit-Vorbereitung und regulatorische Prüfung.",
]

// MARK: - Models

struct Skill: Identifiable {
    var id: String { packageId }
    let name: String
    let packageId: String
    let installs: String?
    let url: String
    let description: String

    var installCommand: String { "npx skills add \(packageId) -g -y" }
    var usageCommand: String { "/\(name)" }

    /// GitHub-URL: nutzt die geparste URL, fällt auf packageId-Konstruktion zurück.
    var sourceURL: URL? {
        if !url.isEmpty, let u = URL(string: url) { return u }
        let repo = packageId.components(separatedBy: "@").first ?? ""
        guard repo.contains("/") else { return nil }
        return URL(string: "https://github.com/\(repo)")
    }

    /// Gibt die geparste Beschreibung zurück — fällt auf die statische Map zurück wenn leer.
    var effectiveDescription: String {
        description.isEmpty ? knownSkillDescriptions[name] ?? "" : description
    }

    /// Parsed install-Zahl für Sortierung: "2.9K" → 2900, "1.5M" → 1_500_000, "150" → 150
    var installCount: Int {
        guard let raw = installs else { return 0 }
        let s = raw.trimmingCharacters(in: .whitespaces).uppercased()
        if s.hasSuffix("M"), let v = Double(s.dropLast()) { return Int(v * 1_000_000) }
        if s.hasSuffix("K"), let v = Double(s.dropLast()) { return Int(v * 1_000) }
        return Int(s) ?? 0
    }

    /// Schätzt den Typ anhand des Package-Namens: agent → .agent, plugin → .plugin, sonst → .skill
    var predictedKind: SkillKind {
        let lower = (packageId + " " + name).lowercased()
        if lower.contains("agent")  { return .agent }
        if lower.contains("plugin") { return .plugin }
        return .skill
    }
}

enum SkillKind: String {
    case skill  = "Skills"
    case agent  = "Agents"
    case plugin = "Plugins"

    var icon: String {
        switch self {
        case .skill:  return "wand.and.stars"
        case .agent:  return "cpu"
        case .plugin: return "puzzlepiece.extension.fill"
        }
    }
}

enum SkillSource {
    case npx
    case claudePlugin
    case projectCommand   // .claude/commands/*.md im Projektordner
}

struct InstalledSkill: Identifiable {
    var id: String {
        switch source {
        case .npx:            return "npx_\(name)_\(path)"
        case .claudePlugin:   return "plugin_\(name)"
        case .projectCommand: return "cmd_\(path)"
        }
    }
    let category: String
    let name: String
    /// npx: Dateisystempfad; claudePlugin: Versions-String (z. B. "v1.0.0")
    let path: String
    let agents: [String]
    let description: String
    let url: String
    let source: SkillSource

    init(category: String, name: String, path: String, agents: [String],
         description: String, url: String, source: SkillSource = .npx) {
        self.category = category
        self.name = name
        self.path = path
        self.agents = agents
        self.description = description
        self.url = url
        self.source = source
    }

    var usageCommand: String { "/\(name)" }

    var isGlobalInstall: Bool {
        expandedPath.hasPrefix(NSHomeDirectory() + "/.agents/")
    }

    var locationLabel: String { isGlobalInstall ? "Global" : category }

    var displayPath: String {
        path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
    }

    var expandedPath: String {
        path.replacingOccurrences(of: "~", with: NSHomeDirectory())
    }

    var githubURL: URL? {
        guard !url.isEmpty else { return nil }
        return URL(string: url)
    }

    var effectiveDescription: String {
        description.isEmpty ? knownSkillDescriptions[name] ?? "" : description
    }

    /// Typ ableiten: claudePlugin → .plugin; projectCommand → .skill; npx: aus dem Pfad
    var kind: SkillKind {
        switch source {
        case .claudePlugin:    return .plugin
        case .projectCommand:  return .skill
        case .npx:
            let lower = path.lowercased()
            if lower.contains("/agents/") { return .agent }
            if lower.contains("/plugins/") { return .plugin }
            return .skill
        }
    }
}
