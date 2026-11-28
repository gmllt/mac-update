import Foundation
import Darwin

public struct CommandResult: Sendable {
    public let status: Int32
    public let stdout: String
    public let stderr: String
    public let timedOut: Bool
    public var succeeded: Bool { status == 0 && !timedOut }
}
private final class Capture: @unchecked Sendable {
    let lock = NSLock()
    var data = Data()
    func append(_ chunk: Data) { lock.lock(); defer { lock.unlock() }; if data.count < 16_000_000 { data.append(chunk) } }
    var text: String { lock.lock(); defer { lock.unlock() }; return String(decoding: data, as: UTF8.self) }
}
public struct CommandRunner: Sendable {
    public init() {}
    public func run(_ command: Command, environment: ToolEnvironment, output: @escaping @Sendable (String) -> Void = { _ in }) async -> CommandResult {
        if AppleSoftwareUpdates.isAuthenticatedCommand(command) {
            guard environment.values["SUDO_PROMPT"] == InteractiveCommandRunner.promptMarker else {
                return CommandResult(status: 126, stdout: "", stderr: "Autorisation Apple non activée.", timedOut: false)
            }
            guard let password = await AdministratorPasswordPrompt.request(operation: environment.values["MAC_UPDATER_OPERATION"] ?? "Mise à jour Apple", volumeOwner: true), !password.contains("\n"), !password.contains("\r") else {
                return CommandResult(status: 125, stdout: "", stderr: "Authentification Apple annulée.", timedOut: false)
            }
            return await runProcess(command, environment: environment, input: Data((password + "\n").utf8), output: output)
        }
        if environment.values["SUDO_PROMPT"] == InteractiveCommandRunner.promptMarker {
            return await InteractiveCommandRunner().run(command, environment: environment, output: output)
        }
        return await runProcess(command, environment: environment, input: nil, output: output)
    }
    /// Input is a private pipe, never a command argument, environment variable or transcript.
    func runProcess(_ command: Command, environment: ToolEnvironment, input: Data?, output: @escaping @Sendable (String) -> Void) async -> CommandResult {
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                guard getuid() != 0 else { continuation.resume(returning: CommandResult(status: 126, stdout: "", stderr: "Exécution root interdite.", timedOut: false)); return }
                guard let path = environment.resolve(command.executable) else { continuation.resume(returning: CommandResult(status: 127, stdout: "", stderr: "Commande absente : \(command.executable)", timedOut: false)); return }
                let process = Process(), out = Pipe(), err = Pipe()
                process.executableURL = URL(fileURLWithPath: path); process.arguments = command.arguments
                process.environment = environment.values
                process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
                let stdin = input == nil ? nil : Pipe()
                process.standardInput = stdin?.fileHandleForReading ?? FileHandle.nullDevice
                process.standardOutput = out; process.standardError = err
                do { try process.run() } catch { continuation.resume(returning: CommandResult(status: 126, stdout: "", stderr: error.localizedDescription, timedOut: false)); return }
                if let stdin, let input {
                    DispatchQueue.global(qos: .utility).async {
                        var secret = input
                        try? stdin.fileHandleForWriting.write(contentsOf: secret)
                        secret.resetBytes(in: secret.startIndex..<secret.endIndex)
                        try? stdin.fileHandleForWriting.close()
                    }
                }
                let captures = [Capture(), Capture()]
                let group = DispatchGroup()
                for (index, pipe) in [out, err].enumerated() {
                    group.enter()
                    DispatchQueue.global(qos: .utility).async {
                        while true {
                            let data = pipe.fileHandleForReading.availableData
                            if data.isEmpty { break }
                            captures[index].append(data)
                            output(String(decoding: data, as: UTF8.self))
                        }
                        group.leave()
                    }
                }
                let deadline = Date().addingTimeInterval(command.timeout)
                var timedOut = false
                while process.isRunning {
                    if Date() > deadline { timedOut = true; process.terminate(); break }
                    Thread.sleep(forTimeInterval: 0.1)
                }
                if timedOut {
                    Thread.sleep(forTimeInterval: 1)
                    if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                }
                process.waitUntilExit()
                // A subprocess may retain a pipe: never block the operation queue indefinitely.
                _ = group.wait(timeout: .now() + 3)
                continuation.resume(returning: CommandResult(status: timedOut ? 124 : process.terminationStatus, stdout: captures[0].text, stderr: captures[1].text, timedOut: timedOut))
            }
        }
    }
}
