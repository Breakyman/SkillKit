import Foundation

class ProjectAnalyzer {
    func detectTechStacks(at path: String) -> [TechStack] {
        guard let contents = try? FileManager.default.contentsOfDirectory(atPath: path) else { return [] }
        var detected: Set<TechStack> = []

        for file in contents {
            switch file {
            case "Package.swift":                         detected.insert(.swift)
            case "tsconfig.json":                         detected.insert(.typescript)
            case "package.json":                          detected.insert(.javascript)
            case "requirements.txt", "setup.py",
                 "pyproject.toml":                        detected.insert(.python)
            case "go.mod":                                detected.insert(.go)
            case "Cargo.toml":                            detected.insert(.rust)
            case "build.gradle.kts", "build.gradle":      detected.insert(.kotlin)
            case "CMakeLists.txt":                        detected.insert(.cpp)
            case "composer.json":                         detected.insert(.php)
            default:
                if file.hasSuffix(".xcodeproj") || file.hasSuffix(".xcworkspace") {
                    detected.insert(.swift)
                } else if file.hasSuffix(".swift") {
                    detected.insert(.swift)
                } else if file.hasSuffix(".ts") || file.hasSuffix(".tsx") {
                    detected.insert(.typescript)
                } else if file.hasSuffix(".kt") {
                    detected.insert(.kotlin)
                } else if file.hasSuffix(".py") {
                    detected.insert(.python)
                } else if file.hasSuffix(".go") {
                    detected.insert(.go)
                } else if file.hasSuffix(".rs") {
                    detected.insert(.rust)
                } else if file.hasSuffix(".cpp") || file.hasSuffix(".cc") {
                    detected.insert(.cpp)
                } else if file.hasSuffix(".php") {
                    detected.insert(.php)
                }
            }
        }

        // TypeScript implies JavaScript — prefer TS
        if detected.contains(.typescript) { detected.remove(.javascript) }

        return Array(detected).sorted { $0.rawValue < $1.rawValue }
    }
}
