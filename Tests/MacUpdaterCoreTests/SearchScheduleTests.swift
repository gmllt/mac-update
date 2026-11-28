import Foundation
import Testing
@testable import MacUpdaterCore

struct SearchScheduleTests {
    private func date(_ value: String) -> Date { ISO8601DateFormatter().date(from: value)! }
    private var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = TimeZone(identifier: "Europe/Paris")!
        return result
    }
    @Test func intervalsAllowCustomDurationsAndRejectInvalidValues() {
        let now = date("2026-11-28T10:00:00Z")
        var schedule = SearchSchedule()
        #expect(schedule.nextDate(after: now) == nil)
        #expect(schedule.checkOnLaunch)
        schedule.enabled = true; schedule.intervalSeconds = 90.5
        #expect(schedule.nextDate(after: now) == now.addingTimeInterval(90.5))
        for value in [0.0, -10, Double.infinity, Double.nan] {
            schedule.intervalSeconds = value
            #expect(schedule.nextDate(after: now) == nil)
        }
    }
    @Test func multipleWeeklySlotsChooseTheEarliestMatchingDay() {
        var monday = CalendarSearchRule()
        monday.frequency = .weekly; monday.weekdays = [2]; monday.hour = 9
        var saturday = CalendarSearchRule()
        saturday.frequency = .weekly; saturday.weekdays = [7]; saturday.hour = 15; saturday.minute = 30
        var schedule = SearchSchedule()
        schedule.enabled = true; schedule.mode = .calendar; schedule.rules = [monday, saturday]
        #expect(schedule.nextDate(after: date("2026-11-28T10:00:00Z"), calendar: calendar) == date("2026-11-28T14:30:00Z"))
        saturday.enabled = false; schedule.rules = [monday, saturday]
        #expect(schedule.nextDate(after: date("2026-11-28T10:00:00Z"), calendar: calendar) == date("2026-11-30T08:00:00Z"))
        monday.weekdays = []; schedule.rules = [monday]
        #expect(schedule.nextDate(after: Date(), calendar: calendar) == nil)
    }
    @Test func monthlyAndLeapYearRulesSkipNonexistentDates() {
        var rule = CalendarSearchRule()
        rule.frequency = .monthly; rule.day = 31
        #expect(rule.nextDate(after: date("2026-02-01T10:00:00Z"), calendar: calendar) == date("2026-03-31T07:00:00Z"))
        rule.frequency = .yearly; rule.month = 2; rule.day = 29
        #expect(rule.nextDate(after: date("2025-01-01T10:00:00Z"), calendar: calendar) == date("2028-02-29T08:00:00Z"))
    }
    @Test func daylightSavingSkipsMissingHoursAndDoesNotRepeatAnHour() throws {
        var rule = CalendarSearchRule()
        rule.hour = 2; rule.minute = 30
        #expect(rule.nextDate(after: date("2026-03-28T10:00:00Z"), calendar: calendar) == date("2026-03-30T00:30:00Z"))
        let first = try #require(rule.nextDate(after: date("2026-10-24T10:00:00Z"), calendar: calendar))
        #expect(first == date("2026-10-25T00:30:00Z"))
        #expect(rule.nextDate(after: first, calendar: calendar) == date("2026-10-26T01:30:00Z"))
    }
    @Test func oneOffSlotsExpireAndConfigurationRoundTrips() throws {
        var once = CalendarSearchRule()
        once.frequency = .once; once.date = date("2026-12-12T12:00:00Z")
        #expect(once.nextDate(after: once.date) == nil)
        #expect(once.nextDate(after: once.date.addingTimeInterval(-1)) == once.date)
        var schedule = SearchSchedule()
        schedule.enabled = true; schedule.mode = .calendar; schedule.rules = [once, CalendarSearchRule()]
        schedule.notifyOnUpdates = true; schedule.checkOnLaunch = false
        #expect(try JSONDecoder().decode(SearchSchedule.self, from: JSONEncoder().encode(schedule)) == schedule)
    }
    @Test func notificationsIgnoreOrderingMaintenanceAndRemovedUpdates() {
        let one = Candidate(.brew, "one", latest: "2")
        let two = Candidate(.npm, "two", latest: "3")
        let old = UpdateNotificationFingerprint.value([one, two])
        #expect(!UpdateNotificationFingerprint.hasNewUpdates([two, one], previous: old))
        #expect(!UpdateNotificationFingerprint.hasNewUpdates([one], previous: old))
        let partial = UpdateNotificationFingerprint.rememberedValue([one], previous: old, complete: false)
        #expect(!UpdateNotificationFingerprint.hasNewUpdates([one, two], previous: partial))
        #expect(UpdateNotificationFingerprint.rememberedValue([], previous: old, complete: true).isEmpty)
        #expect(!UpdateNotificationFingerprint.hasNewUpdates([Candidate(.uv, "tool", maintenance: true)], previous: ""))
        #expect(UpdateNotificationFingerprint.hasNewUpdates([Candidate(.brew, "one", latest: "4")], previous: old))
    }
}
