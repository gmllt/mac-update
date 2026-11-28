import Foundation

public struct CalendarSearchRule: Codable, Equatable, Identifiable, Sendable {
    public enum Frequency: String, Codable, CaseIterable, Sendable { case daily, weekly, monthly, yearly, once }
    public var id = UUID()
    public var enabled = true
    public var frequency: Frequency = .daily
    public var hour = 9
    public var minute = 0
    /// Foundation weekdays: Sunday = 1, Monday = 2.
    public var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    public var day = 1
    public var month = 1
    public var date = Date().addingTimeInterval(3600)
    public init() {}
    public func nextDate(after now: Date, calendar: Calendar = .autoupdatingCurrent) -> Date? {
        guard enabled else { return nil }
        if frequency == .once { return date > now ? date : nil }
        guard (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        var components = DateComponents(hour: hour, minute: minute, second: 0)
        switch frequency {
        case .weekly:
            return weekdays.filter { (1...7).contains($0) }.compactMap { weekday in
                var match = components; match.weekday = weekday
                return calendar.nextDate(after: now, matching: match, matchingPolicy: .strict, repeatedTimePolicy: .first)
            }.min()
        case .monthly:
            guard (1...31).contains(day) else { return nil }; components.day = day
        case .yearly:
            guard (1...31).contains(day), (1...12).contains(month) else { return nil }
            components.day = day; components.month = month
        default: break
        }
        // Nonexistent local times/dates are skipped; repeated hours run only once.
        return calendar.nextDate(after: now, matching: components, matchingPolicy: .strict, repeatedTimePolicy: .first)
    }
}

public struct SearchSchedule: Codable, Equatable, Sendable {
    public enum Mode: String, Codable, CaseIterable, Sendable { case interval, calendar }
    public var enabled = false
    public var checkOnLaunch = true
    public var notifyOnUpdates = false
    public var mode: Mode = .interval
    public var intervalSeconds: Double = 3600
    public var rules: [CalendarSearchRule] = [CalendarSearchRule()]
    public init() {}
    public func nextDate(after now: Date, calendar: Calendar = .autoupdatingCurrent) -> Date? {
        guard enabled else { return nil }
        if mode == .interval {
            guard intervalSeconds.isFinite, intervalSeconds >= 1 else { return nil }
            return now.addingTimeInterval(intervalSeconds)
        }
        return rules.compactMap { $0.nextDate(after: now, calendar: calendar) }.min()
    }
}

public enum UpdateNotificationFingerprint {
    public static func hasNewUpdates(_ items: [Candidate], previous: String) -> Bool {
        let current = Set(value(items).split(separator: "\n").map(String.init))
        let old = Set(previous.split(separator: "\n").map(String.init))
        return !current.subtracting(old).isEmpty
    }
    public static func rememberedValue(_ items: [Candidate], previous: String, complete: Bool) -> String {
        let current = value(items)
        if complete { return current }
        return Set((current + "\n" + previous).split(separator: "\n").map(String.init)).sorted().joined(separator: "\n")
    }
    public static func value(_ items: [Candidate]) -> String {
        items.filter { !$0.maintenance }.map { "\($0.id)|\($0.latest)" }.sorted().joined(separator: "\n")
    }
}
