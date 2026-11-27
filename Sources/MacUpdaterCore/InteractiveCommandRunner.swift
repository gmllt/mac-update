import Foundation
import Darwin

private final class InteractiveCapture: @unchecked Sendable {
    private let lock = NSLock()
    private var text = ""
    func append(_ value: String) { lock.lock(); defer { lock.unlock() }; if text.utf8.count < 16_000_000 { text += value } }
    var value: String { lock.lock(); defer { lock.unlock() }; return text }
}
private final class PasswordResponse: @unchecked Sendable {
    let ready = DispatchSemaphore(value: 0)
    var value: String?
}

/// script(1) supplies a private PTY so sudo/PAM can use Touch ID.
/// The transcript destination is /dev/null and keystroke recording is never enabled.
public struct InteractiveCommandRunner: Sendable {
    public static let promptMarker = "[MAC_UPDATER_SUDO_PASSWORD]:"
    public init() {}
    private static func sudoIsWaiting(descendantOf ancestor: Int32) -> Bool {
        let listing = Process(), pipe = Pipe()
        listing.executableURL = URL(fileURLWithPath: "/bin/ps")
        listing.arguments = ["-axo", "pid=,ppid=,tty=,comm="]
        listing.standardOutput = pipe; listing.standardError = FileHandle.nullDevice
        do { try listing.run() } catch { return false }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        listing.waitUntilExit()
        guard listing.terminationStatus == 0 else { return false }
        let rows = String(decoding: data, as: UTF8.self).split(separator: "\n").map { $0.split(maxSplits: 3, whereSeparator: { $0.isWhitespace }).map(String.init) }.filter { $0.count == 4 }
        var parents: [Int32: Int32] = [:]
        for row in rows { if let pid = Int32(row[0]), let parent = Int32(row[1]) { parents[pid] = parent } }
        for row in rows where row[3] == "/usr/bin/sudo" {
            guard var pid = Int32(row[0]) else { continue }
            var visited = Set<Int32>()
            while pid != ancestor && visited.insert(pid).inserted, let parent = parents[pid] { pid = parent }
            guard pid == ancestor else { continue }
            let terminal = row[2].hasPrefix("ttys") ? row[2] : "tty" + row[2]
            guard terminal.range(of: #"^ttys[0-9]+$"#, options: .regularExpression) != nil else { continue }
            let fd = open("/dev/" + terminal, O_RDONLY | O_NOCTTY | O_NONBLOCK)
            guard fd >= 0 else { continue }
            var attributes = termios()
            let valid = tcgetattr(fd, &attributes) == 0 && attributes.c_lflag & tcflag_t(ECHO) == 0
            close(fd)
            if valid { return true }
        }
        return false
    }
    public func run(_ command: Command, environment: ToolEnvironment, output: @escaping @Sendable (String) -> Void = { _ in }, passwordRequest: (@Sendable () async -> String?)? = nil) async -> CommandResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                guard getuid() != 0, let path = environment.resolve(command.executable) else {
                    continuation.resume(returning: CommandResult(status: 126, stdout: "", stderr: "Commande absente ou exécution root interdite.", timedOut: false)); return
                }
                let process = Process(), input = Pipe(), pipe = Pipe()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/script")
                process.arguments = ["-q", "/dev/null", path] + command.arguments
                process.environment = environment.values
                process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
                process.standardInput = input; process.standardOutput = pipe; process.standardError = pipe
                do { try process.run() } catch {
                    continuation.resume(returning: CommandResult(status: 126, stdout: "", stderr: error.localizedDescription, timedOut: false)); return
                }
                let capture = InteractiveCapture(), reader = DispatchGroup()
                reader.enter()
                DispatchQueue.global(qos: .utility).async {
                    var pending = ""
                    func emit(_ text: String) { capture.append(text); output(text) }
                    while true {
                        let data = pipe.fileHandleForReading.availableData
                        if data.isEmpty { break }
                        pending += String(decoding: data, as: UTF8.self)
                        while let range = pending.range(of: Self.promptMarker) {
                            emit(String(pending[..<range.lowerBound]))
                            pending = String(pending[range.upperBound...])
                            guard passwordRequest != nil || Self.sudoIsWaiting(descendantOf: process.processIdentifier) else {
                                emit("\nDemande de mot de passe non vérifiable : opération interrompue.\n")
                                if process.isRunning { process.terminate() }
                                break
                            }
                            let response = PasswordResponse()
                            Task {
                                if let passwordRequest { response.value = await passwordRequest() }
                                else { response.value = await AdministratorPasswordPrompt.request(operation: environment.values["MAC_UPDATER_OPERATION"] ?? "Mise à jour sélectionnée") }
                                response.ready.signal()
                            }
                            response.ready.wait()
                            if let password = response.value, !password.contains("\n"), !password.contains("\r"), process.isRunning, passwordRequest != nil || Self.sudoIsWaiting(descendantOf: process.processIdentifier) {
                                // sudo has disabled PTY echo before emitting its password prompt.
                                // The input pipe is never captured or logged.
                                var bytes = Array((password + "\n").utf8)
                                try? input.fileHandleForWriting.write(contentsOf: Data(bytes))
                                bytes.withUnsafeMutableBytes { buffer in
                                    if let base = buffer.baseAddress { _ = memset_s(base, buffer.count, 0, buffer.count) }
                                }
                            } else {
                                // Interrupt the password prompt, before the privileged action starts.
                                try? input.fileHandleForWriting.write(contentsOf: Data([3]))
                            }
                            response.value = nil
                        }
                        // Preserve a possible split prompt marker until the next read.
                        let retained = min(pending.count, Self.promptMarker.count - 1)
                        let boundary = pending.index(pending.endIndex, offsetBy: -retained)
                        emit(String(pending[..<boundary])); pending = String(pending[boundary...])
                    }
                    emit(pending)
                    reader.leave()
                }
                let deadline = Date().addingTimeInterval(command.timeout)
                var timedOut = false
                while process.isRunning {
                    if Date() > deadline { timedOut = true; process.terminate(); break }
                    Thread.sleep(forTimeInterval: 0.1)
                }
                if timedOut { Thread.sleep(forTimeInterval: 1); if process.isRunning { kill(process.processIdentifier, SIGKILL) } }
                process.waitUntilExit()
                try? input.fileHandleForWriting.close()
                _ = reader.wait(timeout: .now() + 3)
                continuation.resume(returning: CommandResult(status: timedOut ? 124 : process.terminationStatus, stdout: capture.value, stderr: "", timedOut: timedOut))
            }
        }
    }
}
