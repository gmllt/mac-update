import Foundation
public enum ParseError: Error { case invalid(String) }
public enum UpdateParsers {
    public static func brew(_ data: String) throws -> [Candidate] {
        guard let bytes = data.data(using: .utf8), let root = try JSONSerialization.jsonObject(with: bytes) as? [String: Any], root["formulae"] is [Any], root["casks"] is [Any] else { throw ParseError.invalid("JSON Homebrew") }
        var result: [Candidate] = []
        for (key, kind, flag) in [("formulae", "formula", "--formula"), ("casks", "cask", "--cask")] {
            for row in root[key] as? [[String: Any]] ?? [] {
                guard let name = row["name"] as? String, validName(name) else { continue }
                let current = (row["installed_versions"] as? [String])?.joined(separator: ", ") ?? (row["installed_version"] as? String ?? "")
                let latest = row["current_version"] as? String ?? ""
                // Formula dependencies must be inspected before executing; see preflight.
                result.append(Candidate(.brew, name, current: current, latest: latest, kind: kind, command: Command("brew", ["upgrade"] + (kind == "cask" ? ["--greedy"] : []) + [flag, name], timeout: 3600)))
            }
        }
        return result
    }
    public static func npm(_ data: String) throws -> [Candidate] {
        guard let bytes = data.data(using: .utf8), let rows = try JSONSerialization.jsonObject(with: bytes) as? [String: [String: Any]] else { throw ParseError.invalid("JSON npm") }
        guard rows["error"] == nil else { throw ParseError.invalid("Erreur npm dans le JSON") }
        return rows.sorted(by: { $0.key < $1.key }).compactMap { name, row in
            guard validName(name), let latest = row["latest"] as? String, validName(latest) else { return nil }
            return Candidate(.npm, name, current: row["current"] as? String ?? "", latest: latest, kind: "global", command: Command("npm", ["install", "--global", "\(name)@\(latest)"], timeout: 1800))
        }
    }
    public static func mas(_ text: String) -> [Candidate] {
        text.split(separator: "\n").compactMap { line in
            let pattern = #"^(\d+)\s+(.+?)\s+\((.+?)\s+->\s+(.+?)\)\s*$"#
            let regex = try! NSRegularExpression(pattern: pattern)
            let s = String(line)
            guard let match = regex.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
            func value(_ n: Int) -> String { String(s[Range(match.range(at: n), in: s)!]) }
            return Candidate(.mas, value(2), current: value(3), latest: value(4), kind: value(1), command: Command("mas", ["upgrade", value(1)], timeout: 1800))
        }
    }
    public static func validName(_ text: String) -> Bool {
        !text.isEmpty && !text.hasPrefix("-") && text.range(of: #"^[A-Za-z0-9@][A-Za-z0-9._/@+~:-]*$"#, options: .regularExpression) != nil
    }
}
