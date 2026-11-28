import Foundation

/// Explicit, live-selectable localization. Tool output and commands stay verbatim.
public enum L10n {
    public static func language(preference: String, preferredLanguages: [String] = Locale.preferredLanguages) -> String {
        if preference == "fr" || preference == "en" { return preference }
        for identifier in preferredLanguages {
            let code = identifier.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init)
            if code == "fr" || code == "en" { return code! }
        }
        return "en"
    }
    public static var currentLanguage: String {
        language(preference: ProcessInfo.processInfo.environment["UPMANTLE_PREVIEW_LANGUAGE"] ?? UserDefaults.standard.string(forKey: "languagePreference") ?? UserDefaults(suiteName: "fr.local.mac-updater")?.string(forKey: "languagePreference") ?? "system")
    }
    private static let resources: Bundle = {
        let executableDirectory = Bundle.main.executableURL?.resolvingSymlinksInPath().deletingLastPathComponent()
        let directories = [Bundle.main.resourceURL, Bundle.main.bundleURL, executableDirectory,
                           executableDirectory?.deletingLastPathComponent().appendingPathComponent("Resources")]
        for directory in directories {
            if let url = directory?.appendingPathComponent("Upmantle_MacUpdaterCore.bundle"), let bundle = Bundle(url: url) { return bundle }
        }
        return Bundle.module
    }()
    private static func dictionary(_ language: String) -> [String: String] {
        guard let path = resources.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: language),
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
              let values = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String] else { return [:] }
        return values
    }
    private static let english = dictionary("en")
    private static let french = dictionary("fr")
    private static let englishPatterns: [(NSRegularExpression, String)] = english.keys.filter { $0.contains("%@") }
        .sorted { $0.replacingOccurrences(of: "%@", with: "").count > $1.replacingOccurrences(of: "%@", with: "").count }
        .compactMap { key in
            let pattern = "^" + key.components(separatedBy: "%@").map(NSRegularExpression.escapedPattern(for:)).joined(separator: "(.*?)") + "$"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return nil }
            return (regex, english[key]!)
        }
    public static func text(_ key: String, _ arguments: String..., language: String? = nil) -> String {
        let selected = language ?? currentLanguage
        let format = (selected == "fr" ? french : english)[key] ?? key
        guard !arguments.isEmpty else { return format }
        return render(format, arguments: arguments)
    }
    private static func render(_ format: String, arguments: [String]) -> String {
        let parts = format.components(separatedBy: "%@")
        var result = parts[0]
        for index in 1..<parts.count {
            result += (index <= arguments.count ? arguments[index - 1] : "%@") + parts[index]
        }
        return result
    }
    public static func date(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: currentLanguage)
        formatter.dateStyle = .medium; formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    /// Localize existing state/error descriptions while preserving internal identifiers.
    public static func display(_ value: String, language: String? = nil) -> String {
        guard (language ?? currentLanguage) == "en" else { return value }
        if let exact = english[value] { return exact }
        for (regex, translated) in englishPatterns {
            guard let match = regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)) else { continue }
            let captures = (1..<match.numberOfRanges).compactMap { index -> String? in
                guard let range = Range(match.range(at: index), in: value) else { return nil }
                return String(value[range])
            }
            return render(translated, arguments: captures)
        }
        return value
    }
}
