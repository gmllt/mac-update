import SwiftUI
import AppKit
import MacUpdaterCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var appearanceObservation: NSKeyValueObservation?
    func applicationDidFinishLaunching(_ notification: Notification) {
        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.initial, .new]) { app, _ in
            let dark = app.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            app.applicationIconImage = dark ? BrandArtwork.darkApplicationImage : BrandArtwork.applicationImage
        }
    }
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
@main struct UpmantleApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var store = AppStore()
    init() {
        #if DEBUG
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
                .onAppear { AppRuntime.store = store }
        }.defaultSize(width: 1120, height: 800)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Rechercher les mises à jour") { Task { await store.scan() } }.keyboardShortcut("r").disabled(store.busy)
            }
        }
        MenuBarExtra {
            MenuContent().environmentObject(store)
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
                    Text(store.busy ? "On s’en occupe…" : "Votre Mac, simplement à jour.").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { openApp() } label: { Image(systemName: "arrow.up.right") }.buttonStyle(.plain).help("Ouvrir Upmantle").accessibilityLabel("Ouvrir Upmantle")
            }
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("Mises à jour", systemImage: "arrow.down.app").foregroundStyle(.secondary)
                    Spacer()
                    Text(store.lastScan == nil ? "À rechercher" : "\(store.updatesCount)").font(.headline).monospacedDigit()
                }
                Divider()
                HStack {
                    Label("Espace libre", systemImage: "internaldrive").foregroundStyle(.secondary)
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
                    Label("Rechercher les mises à jour", systemImage: "arrow.clockwise").frame(maxWidth: .infinity).padding(.vertical, 4)
                }.primaryAction().controlSize(.large).disabled(store.busy)
                Button { openApp(); store.prepareUpdates(all: true) } label: {
                    Text("Tout mettre à jour…").frame(maxWidth: .infinity).padding(.vertical, 3)
                }.secondaryAction().controlSize(.large).disabled(store.busy || store.updatable.isEmpty)
            }
            if let date = store.lastScan {
                Text("Dernière recherche : \(date.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button("Ouvrir l’application") { openApp() }.buttonStyle(.plain)
                Spacer()
                Button("Quitter") { NSApp.terminate(nil) }.buttonStyle(.plain)
            }.font(.caption).foregroundStyle(.secondary)
        }.padding(20).frame(width: 340).tint(AppDesign.accent).floatingGlass()
    }
}
