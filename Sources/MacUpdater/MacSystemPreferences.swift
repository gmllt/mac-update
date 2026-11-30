import AppKit
import ServiceManagement
import UserNotifications
import MacUpdaterCore

@MainActor final class MacSystemPreferences: SystemPreferencesClient {
    private let preview: Bool
    init(preview: Bool = false) { self.preview = preview }
    private var isApp: Bool { Bundle.main.bundleURL.pathExtension == "app" }
    private var isInstalled: Bool {
        guard isApp else { return false }
        let path = Bundle.main.bundleURL.standardizedFileURL.path
        let userApps = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path + "/"
        return path.hasPrefix("/Applications/") || path.hasPrefix(userApps)
    }
    func notificationSettings() async -> NotificationPermissionSnapshot {
        if preview { return NotificationPermissionSnapshot(permission: .authorized, alertsEnabled: true, soundsEnabled: true) }
        guard isApp else { return NotificationPermissionSnapshot() }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        let permission: NotificationPermission
        switch settings.authorizationStatus {
        case .notDetermined: permission = .notDetermined
        case .denied: permission = .denied
        case .authorized: permission = .authorized
        case .provisional: permission = .provisional
        @unknown default: permission = .unknown
        }
        return NotificationPermissionSnapshot(permission: permission, alertsEnabled: settings.alertSetting == .enabled, soundsEnabled: settings.soundSetting == .enabled)
    }
    func requestNotificationAuthorization() async throws {
        guard !preview, isApp else { return }
        _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }
    func loginItemState() -> LoginItemState {
        if preview { return .notRegistered }
        guard isInstalled else { return .unavailable }
        switch SMAppService.mainApp.status {
        case .notRegistered: return .notRegistered
        case .enabled: return .enabled
        case .requiresApproval: return .requiresApproval
        case .notFound: return .notFound
        @unknown default: return .unavailable
        }
    }
    func setLaunchAtLogin(_ enabled: Bool) async throws {
        guard !preview, isInstalled else { return }
        if enabled { try SMAppService.mainApp.register() }
        else { try await SMAppService.mainApp.unregister() }
    }
    func sendTestNotification() async throws {
        guard !preview, isApp else { return }
        let content = UNMutableNotificationContent()
        content.title = "Upmantle"
        content.body = L10n.text("Les notifications Upmantle sont prêtes.")
        content.sound = .default
        try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "notification-test", content: content, trigger: nil))
    }
    func openNotificationSettings() -> Bool {
        guard !preview else { return true }
        let identifier = Bundle.main.bundleIdentifier ?? "fr.local.mac-updater"
        for url in SystemSettingsLinks.notificationURLs(bundleIdentifier: identifier) {
            if NSWorkspace.shared.open(url) { return true }
        }
        return NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
    }
    func openLoginItemSettings() {
        guard !preview else { return }
        SMAppService.openSystemSettingsLoginItems()
    }
}
