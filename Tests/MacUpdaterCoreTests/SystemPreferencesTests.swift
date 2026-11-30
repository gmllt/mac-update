import Foundation
import Testing
@testable import MacUpdaterCore

@MainActor private final class SystemPreferencesSpy: SystemPreferencesClient {
    var notification = NotificationPermissionSnapshot(permission: .notDetermined)
    var afterRequest = NotificationPermissionSnapshot(permission: .authorized, alertsEnabled: true, soundsEnabled: true)
    var login = LoginItemState.notRegistered
    var afterRegister = LoginItemState.enabled
    var afterUnregister = LoginItemState.notRegistered
    var failAuthorization = false
    var failRegistration = false
    var holdRead = false
    var pendingRead: CheckedContinuation<Void, Never>?
    var notificationReads = 0
    var testNotifications = 0
    var requests = 0
    var loginChanges: [Bool] = []
    var notificationOpens = 0
    var loginOpens = 0
    var canOpenNotifications = true
    func notificationSettings() async -> NotificationPermissionSnapshot {
        notificationReads += 1
        if holdRead { await withCheckedContinuation { pendingRead = $0 } }
        else { await Task.yield() }
        return notification
    }
    func requestNotificationAuthorization() async throws {
        requests += 1; notification = afterRequest
        if failAuthorization { throw NSError(domain: "FixtureAuthorizationError", code: 1) }
    }
    func loginItemState() -> LoginItemState { login }
    func setLaunchAtLogin(_ enabled: Bool) async throws {
        loginChanges.append(enabled)
        if failRegistration { throw NSError(domain: "FixtureDeniedByPolicy", code: 1) }
        login = enabled ? afterRegister : afterUnregister
    }
    func sendTestNotification() async throws { testNotifications += 1 }
    func openNotificationSettings() -> Bool { notificationOpens += 1; return canOpenNotifications }
    func openLoginItemSettings() { loginOpens += 1 }
}

struct SystemPreferencesTests {
    @Test @MainActor func firstRequestUsesNativeAuthorizationAndVerifiesTheOSState() async {
        let client = SystemPreferencesSpy()
        let controller = SystemPreferencesController(client: client)
        await controller.ensureNotificationPermission()
        #expect(client.requests == 1)
        #expect(client.notificationReads == 2)
        #expect(controller.notifications.canNotify)
        #expect(controller.notifications.alertsEnabled)
        #expect(controller.lastVerified != nil)
        #expect(client.notificationOpens == 0)
    }
    @Test @MainActor func refusedAuthorizationOpensSettingsWithoutRepeatingThePrompt() async {
        let client = SystemPreferencesSpy()
        client.notification.permission = .denied
        let controller = SystemPreferencesController(client: client)
        await controller.ensureNotificationPermission()
        #expect(client.requests == 0 && client.notificationOpens == 1)
        #expect(!controller.notifications.canNotify)
        client.notification = client.afterRequest // User allowed the app in System Settings.
        await controller.refresh()
        #expect(controller.notifications.canNotify)
        client.notification.permission = .denied // User revoked permission outside the app.
        await controller.refresh()
        #expect(!controller.notifications.canNotify)
    }
    @Test @MainActor func requestSuccessAloneDoesNotClaimNotificationsAreAllowed() async {
        let client = SystemPreferencesSpy()
        client.afterRequest.permission = .denied
        let controller = SystemPreferencesController(client: client)
        await controller.ensureNotificationPermission()
        #expect(client.requests == 1 && client.notificationOpens == 1)
        #expect(controller.notifications.permission == .denied)
        #expect(controller.lastError == nil)
    }
    @Test @MainActor func verifiedAuthorizationWinsOverAnEarlierRequestError() async {
        let client = SystemPreferencesSpy(); client.failAuthorization = true
        let controller = SystemPreferencesController(client: client)
        await controller.ensureNotificationPermission()
        #expect(controller.notifications.canNotify && controller.lastError == nil)
    }
    @Test @MainActor func approvalRequiredDoesNotClaimLoginIsEnabledAndIsRechecked() async {
        let client = SystemPreferencesSpy()
        client.afterRegister = .requiresApproval
        let controller = SystemPreferencesController(client: client)
        await controller.setLaunchAtLogin(true)
        #expect(client.loginChanges == [true])
        #expect(controller.loginItem == .requiresApproval)
        #expect(client.loginOpens == 1 && controller.lastError == nil)
        await controller.setLaunchAtLogin(true)
        #expect(client.loginChanges == [true]) // Do not re-register a pending request.
        client.login = .enabled
        await controller.refresh()
        #expect(controller.loginItem == .enabled)
        await controller.setLaunchAtLogin(true)
        #expect(client.loginChanges == [true]) // Idempotent when already enabled.
    }
    @Test @MainActor func disablingPendingLoginRegistrationVerifiesRemoval() async {
        let client = SystemPreferencesSpy()
        client.login = .requiresApproval
        let controller = SystemPreferencesController(client: client)
        await controller.setLaunchAtLogin(false)
        #expect(client.loginChanges == [false])
        #expect(controller.loginItem == .notRegistered && controller.lastError == nil)
        #expect(client.loginOpens == 0)
    }
    @Test @MainActor func rejectedOrUnconfirmedLoginChangesRemainVisible() async {
        let client = SystemPreferencesSpy()
        client.failRegistration = true
        let controller = SystemPreferencesController(client: client)
        await controller.setLaunchAtLogin(true)
        #expect(controller.loginItem == .notRegistered)
        #expect(controller.lastErrorArea == .loginItems && controller.lastError != nil)
        #expect(client.loginOpens == 1)
        client.failRegistration = false; client.afterRegister = .notRegistered
        await controller.setLaunchAtLogin(true)
        #expect(controller.lastError == "Le changement n’a pas été confirmé par macOS.")
        client.login = .enabled; client.afterUnregister = .enabled
        await controller.setLaunchAtLogin(false)
        #expect(controller.loginItem == .enabled && controller.lastError != nil)
    }
    @Test @MainActor func uninstalledAppNeverRegistersItsBuildDirectory() async {
        let client = SystemPreferencesSpy(); client.login = .unavailable
        let controller = SystemPreferencesController(client: client)
        await controller.setLaunchAtLogin(true)
        #expect(client.loginChanges.isEmpty)
        #expect(controller.loginItem == .unavailable && controller.lastError != nil)
    }
    @Test @MainActor func staleReadCannotLeaveTheStatusIndicatorRunning() async {
        let client = SystemPreferencesSpy(); client.login = .unavailable; client.holdRead = true
        let controller = SystemPreferencesController(client: client)
        let oldRefresh = Task { await controller.refresh() }
        while client.pendingRead == nil { await Task.yield() }
        await controller.setLaunchAtLogin(true)
        client.pendingRead?.resume(); client.pendingRead = nil
        await oldRefresh.value
        #expect(!controller.isRefreshing && !controller.isWorking)
        #expect(controller.loginItem == .unavailable)
    }
    @Test @MainActor func unavailableSettingsLinkIsReported() async {
        let client = SystemPreferencesSpy(); client.notification.permission = .denied
        client.canOpenNotifications = false
        let controller = SystemPreferencesController(client: client)
        await controller.ensureNotificationPermission()
        #expect(controller.lastErrorArea == .notifications && controller.lastError != nil)
        #expect(!controller.isWorking)
    }
    @Test @MainActor func simultaneousRequestsUseOnlyOneSystemPrompt() async {
        let client = SystemPreferencesSpy()
        let controller = SystemPreferencesController(client: client)
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<4 { group.addTask { await controller.ensureNotificationPermission() } }
        }
        #expect(client.requests == 1)
        #expect(controller.notifications.canNotify && !controller.isWorking)
    }
    @Test @MainActor func testNotificationAndBackgroundDeliveryRecheckPermissionWithoutPrompting() async {
        let client = SystemPreferencesSpy()
        client.notification = client.afterRequest
        let controller = SystemPreferencesController(client: client)
        await controller.refresh()
        client.notification.permission = .denied // Permission changed after the UI read it.
        await controller.sendTestNotification()
        #expect(client.testNotifications == 0 && !controller.testNotificationSubmitted)
        #expect(await controller.canDeliverNotifications() == false)
        #expect(client.requests == 0 && client.notificationOpens == 0)
        client.notification = client.afterRequest
        #expect(await controller.canDeliverNotifications())
        await controller.sendTestNotification()
        #expect(client.testNotifications == 1 && controller.testNotificationSubmitted)
    }
    @Test func notificationLinksTargetTheAppWithoutQueryInjection() {
        let identifier = "fr.local.mac-updater&unwanted=1"
        let urls = SystemSettingsLinks.notificationURLs(bundleIdentifier: identifier)
        let parts = URLComponents(url: urls[0], resolvingAgainstBaseURL: false)!
        #expect(parts.scheme == "x-apple.systempreferences")
        #expect(parts.path == "com.apple.Notifications-Settings.extension")
        #expect(parts.queryItems?.count == 1)
        #expect(parts.queryItems?.first?.value == identifier)
        #expect(urls.count == 3)
    }
}
