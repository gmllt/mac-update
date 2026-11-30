import SwiftUI
import AppKit
import UserNotifications
import MacUpdaterCore

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private var appearanceObservation: NSKeyValueObservation?
    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.initial, .new]) { app, _ in
            let dark = app.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            app.applicationIconImage = dark ? BrandArtwork.darkApplicationImage : BrandArtwork.applicationImage
        }
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        Task { @MainActor in AppRuntime.openMainWindow?() }
        completionHandler()
    }
    func applicationDidBecomeActive(_ notification: Notification) {
        Task { @MainActor in await AppRuntime.store?.systemPreferences.refresh() }
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard AppRuntime.store?.busy == true else { return .terminateNow }
        let alert = NSAlert(); alert.messageText = L10n.text("Une opération est en cours")
        alert.informativeText = L10n.text("Attendez sa fin. Vous pouvez arrêter les opérations suivantes depuis la fenêtre principale.")
        alert.addButton(withTitle: L10n.text("Continuer"))
        alert.runModal()
        return .terminateCancel
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
@MainActor enum AppRuntime { static weak var store: AppStore?; static var openMainWindow: (() -> Void)? }
@main struct UpmantleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var store = AppStore()
    init() {
        #if DEBUG
        if CommandLine.arguments.contains("--test-background-services") {
            MainActor.assumeIsolated {
                NSApplication.shared.setActivationPolicy(.prohibited)
                Task { await BackgroundServicesChecks.run(); exit(0) }
                RunLoop.main.run()
            }
            exit(1)
        }
        if let index = CommandLine.arguments.firstIndex(of: "--render-ui-previews"), CommandLine.arguments.count > index + 1 {
            MainActor.assumeIsolated { DesignPreviewRenderer.render(to: URL(fileURLWithPath: CommandLine.arguments[index + 1])) }
            exit(0)
        }
        #endif
    }
    var body: some Scene {
        Window("Upmantle", id: "main") {
            MainView().environmentObject(store)
                .preferredColorScheme(AppDesign.scheme(store.appearance))
                .environment(\.locale, Locale(identifier: L10n.language(preference: store.languagePreference)))
                .onAppear { AppRuntime.store = store; store.startBackgroundServices(); Task { await store.systemPreferences.refresh() } }
        }.defaultSize(width: 1120, height: 800)
        .commands {
            CommandGroup(after: .newItem) {
                Button(L10n.text("Rechercher les mises à jour")) { Task { await store.scan() } }.keyboardShortcut("r").disabled(store.busy)
            }
        }
        MenuBarExtra {
            MenuContent().environmentObject(store)
                .environment(\.locale, Locale(identifier: L10n.language(preference: store.languagePreference)))
                .preferredColorScheme(AppDesign.scheme(store.appearance))
        } label: {
            Image(nsImage: BrandArtwork.menuImage).renderingMode(.template).accessibilityLabel("Upmantle")
        }.menuBarExtraStyle(.window)
    }
}
struct MenuContent: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.openWindow) var openWindow
    private func openApp() { openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true) }
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                BrandMark(size: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Upmantle").font(.headline)
                    Text(store.busy ? L10n.text("On s’en occupe…") : L10n.text("Votre Mac, simplement à jour.")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { openApp() } label: { Image(systemName: "arrow.up.right") }.buttonStyle(.plain).help(L10n.text("Ouvrir Upmantle")).accessibilityLabel(L10n.text("Ouvrir Upmantle"))
            }
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(L10n.text("Mises à jour"), systemImage: "arrow.down.app").foregroundStyle(.secondary)
                    Spacer()
                    Text(store.lastScan == nil ? L10n.text("À rechercher") : "\(store.updatesCount)").font(.headline).monospacedDigit()
                }
                Divider()
                HStack {
                    Label(L10n.text("Espace libre"), systemImage: "internaldrive").foregroundStyle(.secondary)
                    Spacer()
                    Text(bytes(store.diskFree)).font(.headline).monospacedDigit()
                }
            }.font(.callout).padding(16).softCard()
            if store.busy {
                Text(store.current).font(.callout).lineLimit(2)
                ProgressView(value: store.progress).tint(AppDesign.accent)
            }
            VStack(spacing: 8) {
                Button { Task { await store.scan() } } label: {
                    Label(L10n.text("Rechercher les mises à jour"), systemImage: "arrow.clockwise").frame(maxWidth: .infinity).padding(.vertical, 4)
                }.primaryAction().controlSize(.large).disabled(store.busy)
                Button { openApp(); store.prepareUpdates(all: true) } label: {
                    Text(L10n.text("Tout mettre à jour…")).frame(maxWidth: .infinity).padding(.vertical, 3)
                }.secondaryAction().controlSize(.large).disabled(store.busy || store.updatable.isEmpty)
            }
            if let date = store.lastScan {
                Text(L10n.text("Dernière recherche : %@", String(describing: L10n.date(date)))).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button(L10n.text("Ouvrir l’application")) { openApp() }.buttonStyle(.plain)
                Spacer()
                Button(L10n.text("Quitter")) { NSApp.terminate(nil) }.buttonStyle(.plain)
            }.font(.caption).foregroundStyle(.secondary)
        }.padding(20).frame(width: 340).tint(AppDesign.accent).floatingGlass()
    }
}
