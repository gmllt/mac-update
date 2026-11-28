import Foundation

public enum Manager: String, Codable, CaseIterable, Identifiable, Sendable {
    case brew, mas, npm, go, pipx, uv, rustup, cargo, vscode, intellij, claude, sparkle, macOS
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .brew: return "Homebrew"
        case .mas: return "Mac App Store"
        case .npm: return "NPM"
        case .go: return "Go"
        case .pipx: return "pipx"
        case .uv: return "uv"
        case .rustup: return "Rust"
        case .cargo: return "Cargo"
        case .vscode: return "VS Code"
        case .intellij: return "IntelliJ IDEA"
        case .claude: return "Claude Code"
        case .sparkle: return "Sparkle"
        case .macOS: return "macOS"
        }
    }
    public var executable: String {
        switch self {
        case .cargo: return "cargo-install-update"
        case .vscode: return "code"
        case .intellij: return "idea"
        case .sparkle: return "mac-updater-sparkle"
        case .macOS: return "softwareupdate"
        default: return rawValue
        }
    }
}
public struct Command: Codable, Hashable, Sendable {
    public let executable: String
    public let arguments: [String]
    public let timeout: TimeInterval
    public init(_ executable: String, _ arguments: [String], timeout: TimeInterval = 300) {
        self.executable = executable; self.arguments = arguments; self.timeout = timeout
    }
    public var display: String { ([executable] + arguments).map { "'" + $0.replacingOccurrences(of: "'", with: "'\\''") + "'" }.joined(separator: " ") }
}
public struct Candidate: Identifiable, Hashable, Sendable {
    public let manager: Manager
    public let name: String
    public let current: String
    public let latest: String
    public let kind: String
    public let command: Command?
    public let note: String
    public let maintenance: Bool
    public let applicationPath: String?
    public var id: String { "\(manager.rawValue):\(kind):\(applicationPath ?? name)" }
    public init(_ manager: Manager, _ name: String, current: String = "", latest: String = "", kind: String = "", command: Command? = nil, note: String = "", maintenance: Bool = false, applicationPath: String? = nil) {
        self.manager = manager; self.name = name; self.current = current; self.latest = latest; self.kind = kind; self.command = command; self.note = note; self.maintenance = maintenance; self.applicationPath = applicationPath
    }
}
public struct ManagerState: Identifiable, Sendable {
    public let manager: Manager
    public var path: String?
    public var detail: String
    public var id: Manager { manager }
    public init(_ manager: Manager, path: String?, detail: String) { self.manager = manager; self.path = path; self.detail = detail }
}
public struct OperationRecord: Codable, Identifiable, Sendable {
    public var id = UUID()
    public let date: Date
    public let title: String
    public let command: String
    public let status: Int32
    public let duration: Double
    public let logFile: String
    public let diskDelta: Int64?
    public init(date: Date, title: String, command: String, status: Int32, duration: Double, logFile: String, diskDelta: Int64?) {
        self.date = date; self.title = title; self.command = command; self.status = status; self.duration = duration; self.logFile = logFile; self.diskDelta = diskDelta
    }
}
public enum Disk {
    public static func available(at url: URL = FileManager.default.homeDirectoryForCurrentUser) -> Int64? {
        guard let attrs = try? FileManager.default.attributesOfFileSystem(forPath: url.path), let value = attrs[.systemFreeSize] as? NSNumber else { return nil }
        return value.int64Value
    }
}
