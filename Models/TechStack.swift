import SwiftUI

enum TechStack: String, Codable, CaseIterable, Identifiable {
    case swift = "Swift"
    case typescript = "TypeScript"
    case javascript = "JavaScript"
    case python = "Python"
    case go = "Go"
    case rust = "Rust"
    case kotlin = "Kotlin"
    case cpp = "C++"
    case php = "PHP"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .swift:      return .orange
        case .typescript: return .blue
        case .javascript: return Color(red: 0.8, green: 0.7, blue: 0.0)
        case .python:     return .green
        case .go:         return .cyan
        case .rust:       return Color(red: 0.7, green: 0.3, blue: 0.1)
        case .kotlin:     return .purple
        case .cpp:        return .indigo
        case .php:        return Color(red: 0.4, green: 0.4, blue: 0.7)
        }
    }

    var searchQuery: String {
        switch self {
        case .swift:      return "swift swiftui"
        case .typescript: return "typescript react"
        case .javascript: return "javascript node"
        case .python:     return "python"
        case .go:         return "golang"
        case .rust:       return "rust"
        case .kotlin:     return "kotlin android"
        case .cpp:        return "cpp"
        case .php:        return "php"
        }
    }

    /// Empfohlene Skills mit Begründung, warum sie für diesen Tech-Stack nützlich sind
    var skillRecommendations: [(name: String, reason: String)] {
        switch self {
        case .swift:
            return [
                ("swiftui-pro",                 "SwiftUI Views, State Management & Performance-Optimierung"),
                ("swiftui-expert-skill",        "SwiftUI Best Practices, moderne APIs & iOS 26 Liquid Glass"),
                ("swiftui-patterns",            "SwiftUI Architektur-Patterns & @Observable State Management"),
                ("swiftui-performance-audit",   "Performance-Bottlenecks in SwiftUI-Views analysieren & beheben"),
                ("swiftui-liquid-glass",        "iOS 26 Glasmorphism-Komponenten direkt in SwiftUI"),
                ("swiftui-ui-patterns",         "Wiederverwendbare UI-Patterns für iOS/macOS"),
                ("swift-concurrency-6-2",       "Swift 6.2 Concurrency — single-threaded default, @concurrent"),
                ("swift-actor-persistence",     "Thread-sichere Datenpersistenz mit Actors"),
                ("liquid-glass-design",         "iOS 26 Liquid Glass Design System"),
                ("foundation-models-on-device", "On-device KI mit Apple FoundationModels (iOS 26+)"),
                ("swift-protocol-di-testing",   "Protokoll-basiertes Dependency Injection & Testing"),
            ]
        case .typescript:
            return [
                ("coding-standards",   "TypeScript/React Best Practices & Patterns"),
                ("frontend-patterns",  "React, Next.js, State Management & Performance"),
                ("api-design",         "REST API Design, Versionierung & Fehlerbehandlung"),
                ("e2e-testing",        "Playwright E2E Tests, Page Object Model & CI/CD"),
                ("frontend-design",    "Hochwertige UI/UX-Implementierung"),
                ("backend-patterns",   "Node.js, Express & Next.js API-Patterns"),
            ]
        case .javascript:
            return [
                ("coding-standards",  "JS Best Practices & Clean Code"),
                ("frontend-patterns", "Frontend-Patterns & Komponentendesign"),
                ("backend-patterns",  "Node.js Backend-Architektur"),
                ("api-design",        "REST API Design & Dokumentation"),
            ]
        case .python:
            return [
                ("python-patterns", "Pythonische Idiome, PEP 8 & Type Hints"),
                ("python-testing",  "pytest, TDD, Fixtures & Mocking"),
                ("python-review",   "Code-Qualität, Sicherheit & Pythonic Idiome"),
                ("postgres-patterns","PostgreSQL Query-Optimierung & Schema-Design"),
            ]
        case .go:
            return [
                ("go-review",  "Idiomatisches Go, Concurrency-Sicherheit & Error Handling"),
                ("go-test",    "TDD mit Table-driven Tests, 80%+ Coverage"),
                ("go-build",   "Build-Fehler, go vet & Linter-Probleme lösen"),
            ]
        case .rust:
            return [
                ("rust-review", "Ownership, Lifetimes, Unsafe Usage & idiomatic Rust"),
                ("rust-test",   "TDD mit cargo-llvm-cov, 80%+ Coverage"),
                ("rust-build",  "Borrow-Checker-Fehler & Dependency-Probleme lösen"),
            ]
        case .kotlin:
            return [
                ("kotlin-review", "Kotlin-Idiome, Null Safety & Coroutine-Sicherheit"),
                ("kotlin-test",   "Kotest TDD & Kover Coverage"),
                ("kotlin-build",  "Kotlin/Gradle Build-Fehler lösen"),
                ("gradle-build",  "Gradle für Android & KMP Projekte"),
            ]
        case .cpp:
            return [
                ("cpp-review", "Memory Safety, modernes C++ & Concurrency"),
                ("cpp-test",   "TDD mit GoogleTest & gcov/lcov Coverage"),
                ("cpp-build",  "CMake-Fehler & Linker-Probleme lösen"),
            ]
        case .php:
            return [
                ("backend-patterns",  "Backend-Architektur & Server-seitige Patterns"),
                ("api-design",        "REST API Design & Rate Limiting"),
                ("postgres-patterns", "Datenbank-Optimierung & Sicherheit"),
            ]
        }
    }
}
