import Foundation
import Combine

public enum NotificationPermission: String, Sendable { case unknown, notDetermined, denied, authorized, provisional }
public struct NotificationPermissionSnapshot: Equatable, Sendable {
    public var permission: NotificationPermission
    public var alertsEnabled: Bool
    public var soundsEnabled: Bool
    public init(permission: NotificationPermission = .unknown, alertsEnabled: Bool = false, soundsEnabled: Bool = false) {
        self.permission = permission; self.alertsEnabled = alertsEnabled; self.soundsEnabled = soundsEnabled
    }
    public var canNotify: Bool { permission == .authorized || permission == .provisional }
}
public enum LoginItemState: String, Sendable { case unavailable, notRegistered, enabled, requiresApproval, notFound }
public enum SystemPreferenceArea: Equatable, Sendable { case notifications, loginItems }

@MainActor public protocol SystemPreferencesClient: AnyObject {
    func notificationSettings() async -> NotificationPermissionSnapshot
    func requestNotificationAuthorization() async throws
    func loginItemState() -> LoginItemState
    func setLaunchAtLogin(_ enabled: Bool) async throws
    func sendTestNotification() async throws
    func openNotificationSettings() -> Bool
    func openLoginItemSettings()
}

/// OS state is authoritative. A successful request alone never means permission was granted.
@MainActor public final class SystemPreferencesController: ObservableObject {
    @Published public private(set) var notifications = NotificationPermissionSnapshot()
    @Published public private(set) var loginItem = LoginItemState.unavailable
    @Published public private(set) var isWorking = false
    @Published public private(set) var isRefreshing = false
    @Published public private(set) var testNotificationSubmitted = false
    @Published public private(set) var lastVerified: Date?
    @Published public private(set) var lastError: String?
    @Published public private(set) var lastErrorArea: SystemPreferenceArea?
    private let client: any SystemPreferencesClient
    private var generation = 0
    public init(client: any SystemPreferencesClient) { self.client = client }
    private func readState() async {
        generation += 1
        let ticket = generation
        isRefreshing = true
        defer { if ticket == generation { isRefreshing = false } }
        let state = await client.notificationSettings()
        guard ticket == generation else { return }
        notifications = state
        loginItem = client.loginItemState()
        lastVerified = Date()
    }
    private func clearError() { lastError = nil; lastErrorArea = nil }
    public func refresh() async {
        guard !isWorking else { return }
        clearError()
        await readState()
    }
    public func ensureNotificationPermission() async {
        guard !isWorking else { return }
        isWorking = true; generation += 1; isRefreshing = false; clearError()
        defer { isWorking = false }
        await readState()
        if notifications.permission == .notDetermined {
            do { try await client.requestNotificationAuthorization() }
            catch { lastError = error.localizedDescription; lastErrorArea = .notifications }
            await readState()
        }
        if notifications.canNotify { clearError() }
        if notifications.permission == .denied { openNotificationSettings() }
        if notifications.permission == .unknown {
            lastError = "Les permissions macOS sont disponibles dans l’application installée."
            lastErrorArea = .notifications
        }
    }
    public func canDeliverNotifications() async -> Bool {
        guard !isWorking else { return false }
        await readState()
        return !isWorking && notifications.canNotify
    }
    public func sendTestNotification() async {
        guard !isWorking else { return }
        isWorking = true; generation += 1; isRefreshing = false; clearError(); testNotificationSubmitted = false
        defer { isWorking = false }
        await readState()
        guard notifications.canNotify else {
            lastError = "Autorisez d’abord les notifications dans macOS."
            lastErrorArea = .notifications
            return
        }
        do { try await client.sendTestNotification(); testNotificationSubmitted = true }
        catch { lastError = error.localizedDescription; lastErrorArea = .notifications }
    }
    public func openNotificationSettings() {
        if !client.openNotificationSettings() {
            lastError = "Impossible d’ouvrir les réglages des notifications."
            lastErrorArea = .notifications
        }
    }
    public func openLoginItemSettings() { client.openLoginItemSettings() }
    public func setLaunchAtLogin(_ enabled: Bool) async {
        guard !isWorking else { return }
        isWorking = true; generation += 1; isRefreshing = false; clearError()
        defer { isWorking = false }
        let before = client.loginItemState()
        guard before != .unavailable else {
            loginItem = before
            lastError = "Installez Upmantle dans Applications pour gérer l’ouverture de session."
            lastErrorArea = .loginItems
            return
        }
        if (enabled && before != .enabled && before != .requiresApproval) || (!enabled && before != .notRegistered) {
            do { try await client.setLaunchAtLogin(enabled) }
            catch { lastError = error.localizedDescription; lastErrorArea = .loginItems }
        }
        await readState()
        let confirmed = enabled ? loginItem == .enabled : loginItem == .notRegistered
        if confirmed { clearError() }
        else {
            if enabled && loginItem == .requiresApproval { clearError() }
            else if lastError == nil {
                lastError = "Le changement n’a pas été confirmé par macOS."
                lastErrorArea = .loginItems
            }
            client.openLoginItemSettings()
        }
    }
}

public enum SystemSettingsLinks {
    public static func notificationURLs(bundleIdentifier: String) -> [URL] {
        var direct = URLComponents()
        direct.scheme = "x-apple.systempreferences"
        direct.path = "com.apple.Notifications-Settings.extension"
        direct.queryItems = [URLQueryItem(name: "id", value: bundleIdentifier)]
        return [direct.url,
                URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension"),
                URL(string: "x-apple.systempreferences:com.apple.preference.notifications")].compactMap { $0 }
    }
}
