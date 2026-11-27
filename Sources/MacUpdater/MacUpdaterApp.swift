import SwiftUI
import AppKit
import MacUpdaterCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard AppRuntime.store?.busy == true else { return .terminateNow }
        let alert = NSAlert(); alert.messageText = "Une opération est en cours"
        alert.informativeText = "Attendez sa fin. Vous pouvez arrêter les opérations suivantes depuis la fenêtre principale."
        alert.addButton(withTitle: "Continuer")
        alert.runModal()
        return .terminateCancel
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
@MainActor enum AppRuntime { static weak var store: AppStore? }
@main struct MacUpdaterApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var store = AppStore()
    var body: some Scene {
        Window("Mac Updater", id: "main") {
            MainView().environmentObject(store)
                .preferredColorScheme(store.appearance == "dark" ? .dark : store.appearance == "light" ? .light : nil)
                .onAppear { AppRuntime.store = store }
        }.defaultSize(width: 1080, height: 760)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Rechercher les mises à jour") { Task { await store.scan() } }.keyboardShortcut("r").disabled(store.busy)
            }
        }
        MenuBarExtra("Mac Updater", systemImage: "arrow.triangle.2.circlepath.circle") {
            MenuContent().environmentObject(store)
        }
    }
}
struct MenuContent: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.openWindow) var openWindow
    var body: some View {
        Text(store.busy ? store.current : "\(store.updatesCount) mise(s) à jour détectée(s)")
        Button("Ouvrir Mac Updater") { openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true) }
        Button("Rechercher") { Task { await store.scan() } }.disabled(store.busy)
        Button("Tout mettre à jour…") { openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true); store.prepareUpdates(all: true) }.disabled(store.busy || store.updatable.isEmpty)
        Divider()
        Button("Quitter") { NSApp.terminate(nil) }
    }
}
