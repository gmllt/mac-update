import SwiftUI
import AppKit
import UserNotifications
import MacUpdaterCore

extension AppStore {
    func startBackgroundServices() {
        guard !backgroundServicesStarted, !CommandLine.arguments.contains("--render-ui-previews") else { return }
        backgroundServicesStarted = true
        rescheduleSearch()
        if schedule.checkOnLaunch { automaticSearchDue = true }
        updateAutomaticSearchTimer()
        Task { await automaticSearchTick() }
    }
    func rescheduleSearch() {
        nextAutomaticSearch = schedule.nextDate(after: Date())
        automaticSearchDue = false
        automaticSearchRetryAfter = nil
        if backgroundServicesStarted { updateAutomaticSearchTimer() }
    }
    private func updateAutomaticSearchTimer() {
        guard backgroundServicesStarted else { return }
        let needed = nextAutomaticSearch != nil || automaticSearchDue || automaticSearchRunning
        guard needed else { searchTimer?.invalidate(); searchTimer = nil; return }
        guard searchTimer == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.automaticSearchTick() }
        }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        searchTimer = timer
    }
    func automaticSearchTick(now: Date = Date()) async {
        guard !automaticSearchRunning else { return }
        let zone = TimeZone.autoupdatingCurrent.identifier
        if zone != scheduleTimeZone || now < lastScheduleTick {
            scheduleTimeZone = zone
            if schedule.mode == .calendar { nextAutomaticSearch = schedule.nextDate(after: now) }
        }
        lastScheduleTick = now
        if schedule.enabled, let next = nextAutomaticSearch, now >= next { automaticSearchDue = true }
        guard automaticSearchDue, !busy, !confirmUpdates, !confirmCleanup, error == nil,
              automaticSearchRetryAfter.map({ now >= $0 }) ?? true else { return }
        automaticSearchRunning = true
        let ran: Bool
        #if DEBUG
        if let operation = automaticSearchOverride { ran = await operation() }
        else { ran = await scan(automatic: true) }
        #else
        ran = await scan(automatic: true)
        #endif
        automaticSearchRunning = false
        if ran {
            automaticSearchDue = false
            nextAutomaticSearch = schedule.nextDate(after: Date())
            automaticSearchRetryAfter = nil
        } else {
            // A separate CLI operation may hold the shared lock. Defer without alerts.
            automaticSearchRetryAfter = Date().addingTimeInterval(60)
        }
        updateAutomaticSearchTimer()
    }
    func enableUpdateNotifications(_ enabled: Bool) {
        schedule.notifyOnUpdates = enabled
        guard enabled else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { allowed, failure in
            Task { @MainActor in
                if !allowed {
                    self.schedule.notifyOnUpdates = false
                    self.error = failure?.localizedDescription ?? L10n.text("Notifications refusées. Vérifier Réglages Système.")
                }
            }
        }
    }
    func notifyAboutAvailableUpdates() {
        let fingerprint = UpdateNotificationFingerprint.value(items)
        if fingerprint.isEmpty {
            // Only a complete successful scan can clear the previous notification set.
            if lastScanFailures == 0 { lastNotifiedUpdates = "" }
            return
        }
        guard schedule.notifyOnUpdates, pendingUpdateNotification == nil,
              UpdateNotificationFingerprint.hasNewUpdates(items, previous: lastNotifiedUpdates) else { return }
        let remembered = UpdateNotificationFingerprint.rememberedValue(items, previous: lastNotifiedUpdates, complete: lastScanFailures == 0)
        pendingUpdateNotification = fingerprint
        let content = UNMutableNotificationContent()
        content.title = "Upmantle"
        content.body = updatesCount == 1 ? L10n.text("Une mise à jour est disponible. Ouvrez Upmantle pour la consulter.") : L10n.text("%@ mises à jour disponibles. Ouvrez Upmantle pour les consulter.", String(updatesCount))
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "available-updates", content: content, trigger: nil)) { failure in
            Task { @MainActor in
                self.pendingUpdateNotification = nil
                if let failure { self.error = L10n.text("Notification : %@", failure.localizedDescription) }
                else { self.lastNotifiedUpdates = remembered }
            }
        }
    }
}
