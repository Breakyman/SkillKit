import Foundation

enum ShellError: LocalizedError {
    case commandFailed(String)
    var errorDescription: String? {
        switch self { case .commandFailed(let msg): return msg }
    }
}

class ShellService {
    func run(_ command: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/bin/zsh")
                // Source nvm + common node paths so npx is found from within the app
                let home = NSHomeDirectory()
                let wrapped = """
                    export PATH="/usr/local/bin:/opt/homebrew/bin:/opt/homebrew/sbin:\(home)/.local/bin:$PATH"; \
                    [ -s "\(home)/.nvm/nvm.sh" ] && . "\(home)/.nvm/nvm.sh"; \
                    \(command)
                    """
                process.arguments = ["-l", "-c", wrapped]

                let outPipe = Pipe()
                let errPipe = Pipe()
                process.standardOutput = outPipe
                process.standardError = errPipe

                do {
                    try process.run()
                    process.waitUntilExit()
                    let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                    let output = String(data: outData, encoding: .utf8) ?? ""
                    if process.terminationStatus != 0 {
                        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                        let errOutput = String(data: errData, encoding: .utf8) ?? ""
                        continuation.resume(throwing: ShellError.commandFailed(
                            errOutput.isEmpty ? output : errOutput
                        ))
                        return
                    }
                    continuation.resume(returning: output)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
