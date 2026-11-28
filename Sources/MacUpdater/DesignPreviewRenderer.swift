#if DEBUG
import AppKit
import SwiftUI
import MacUpdaterCore

/// Read-only visual fixtures. No scan, update, cleanup or history persistence is executed.
@MainActor enum DesignPreviewRenderer {
    static func render(to directory: URL) {
        do { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) } catch { fatalError("Preview output: \(error)") }
        let application = NSApplication.shared
        let store = AppStore()
        store.managers = Manager.allCases.map { ManagerState($0, path: $0 == .cargo ? nil : "/example/\($0.executable)", detail: $0 == .cargo ? "Non installé" : "Détecté · dernière recherche terminée") }
        store.diskFree = 186 * 1_073_741_824
        store.recovered = 3_435_973_836
        store.lastScan = Date()
        store.items = [
            Candidate(.brew, "ripgrep", current: "14.1.0", latest: "14.1.1", kind: "formula", command: Command("brew", ["upgrade", "--formula", "ripgrep"])),
            Candidate(.brew, "git", current: "2.48.0", latest: "2.49.0", kind: "formula", command: Command("brew", ["upgrade", "--formula", "git"])),
            Candidate(.npm, "typescript", current: "5.7.2", latest: "5.8.3", kind: "global", command: Command("npm", ["update", "--global", "typescript"])),
            Candidate(.mas, "Application", current: "1.2", latest: "1.3", kind: "1234", command: Command("mas", ["upgrade", "1234"])),
            Candidate(.uv, "ruff", current: "0.10.0", kind: "outil", command: Command("uv", ["tool", "upgrade", "ruff"]), maintenance: true),
        ]
        store.selected = Set(store.items.prefix(3).map(\.id))
        store.statuses = [store.items[0].id: "En cours", store.items[1].id: "Terminé", store.items[2].id: "Échec"]
        store.log = "[10:24:12] Recherche terminée · 4 mises à jour disponibles\n[10:24:14] ✓ git · mise à jour terminée\n[10:24:15] → ripgrep · téléchargement en cours…\n[10:24:16] typescript : connexion indisponible, code 1\n[10:24:16] La file continue avec les autres opérations."
        store.brewURL = URL(fileURLWithPath: "/Users/example/.homebrew/Brewfile")
        store.brewText = "# Outils de développement\nbrew \"git\"\nbrew \"ripgrep\"\ncask \"rectangle\"\n"
        store.history = [
            OperationRecord(date: Date(), title: "Homebrew · git", command: "brew upgrade --formula git", status: 0, duration: 18, logFile: "/tmp/example.log", diskDelta: nil),
            OperationRecord(date: Date(), title: "NPM · typescript", command: "npm update --global typescript", status: 1, duration: 4, logFile: "/tmp/example.log", diskDelta: nil),
            OperationRecord(date: Date(), title: "Application · autorisation requise", command: "Précontrôle", status: 125, duration: 1, logFile: "/tmp/example.log", diskDelta: nil),
            OperationRecord(date: Date(), title: "Nettoyage standard", command: "Caches de développement", status: 0, duration: 9, logFile: "/tmp/example.log", diskDelta: 3_435_973_836)
        ]
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", NSAppearance.Name.darkAqua)] {
            application.appearance = NSAppearance(named: appearance)
            for page in Page.allCases {
                store.busy = page == .updates
                store.completed = 1; store.total = 5
                store.current = store.busy ? "Mise à jour · ripgrep" : "Prêt"
                let view = MainView(initialPage: page, logsInitiallyVisible: page == .updates).environmentObject(store).environment(\.controlActiveState, .key)
                let host = NSHostingView(rootView: view)
                let window = NSWindow(contentRect: NSRect(x: -20000, y: 20000, width: 1120, height: 800), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
                window.title = "Upmantle"
                window.contentView = host
                window.orderFront(nil)
                RunLoop.main.run(until: Date().addingTimeInterval(0.3))
                host.layoutSubtreeIfNeeded()
                captureWindowIfRequested(window, to: directory.appendingPathComponent(name + "-native-" + page.id + ".png"))
                guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { fatalError("Cannot create preview bitmap") }
                host.cacheDisplay(in: host.bounds, to: bitmap)
                let filename = "\(name)-\(page.id).png"
                do { try bitmap.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(filename)) } catch { fatalError("Preview image: \(error)") }
                window.orderOut(nil)
            }
        }
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", NSAppearance.Name.darkAqua)] {
            application.appearance = NSAppearance(named: appearance)
            store.busy = false
            let host = NSHostingView(rootView: MenuContent().environmentObject(store))
            let size = host.fittingSize
            let window = NSWindow(contentRect: NSRect(x: -20000, y: 20000, width: size.width, height: size.height), styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = host
            window.orderFront(nil)
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
            host.layoutSubtreeIfNeeded()
            captureWindowIfRequested(window, to: directory.appendingPathComponent(name + "-native-menu.png"))
            let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: bitmap)
            try! bitmap.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(name + "-menu.png"))
            window.orderOut(nil)
        }
        // Confirmation fixtures never execute the displayed operations or change preferences.
        store.pending = AppleSoftwareUpdates.parse("* Label: macOS Example 27.3-AB123")
        store.busy = false
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", NSAppearance.Name.darkAqua)] {
            application.appearance = NSAppearance(named: appearance)
            let host = NSHostingView(rootView: UpdateConfirmation().environmentObject(store).background(AppDesign.canvas))
            let size = host.fittingSize
            let window = NSWindow(contentRect: NSRect(x: -20000, y: 20000, width: size.width, height: size.height), styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = host
            window.orderFront(nil)
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
            host.layoutSubtreeIfNeeded()
            let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
            host.cacheDisplay(in: host.bounds, to: bitmap)
            try! bitmap.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(name + "-apple-confirmation.png"))
            window.orderOut(nil)
        }
        store.pending = []
        // Reuse the exact same hosting view to verify a live system appearance change.
        store.busy = false
        let liveHost = NSHostingView(rootView: AnyView(MainView().environmentObject(store)))
        let liveWindow = NSWindow(contentRect: NSRect(x: -20000, y: 20000, width: 1120, height: 800), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        liveWindow.contentView = liveHost
        liveWindow.orderFront(nil)
        for (name, appearance) in [("system-transition-light", NSAppearance.Name.aqua), ("system-transition-dark", NSAppearance.Name.darkAqua)] {
            application.appearance = NSAppearance(named: appearance)
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
            liveHost.layoutSubtreeIfNeeded()
            let bitmap = liveHost.bitmapImageRepForCachingDisplay(in: liveHost.bounds)!
            liveHost.cacheDisplay(in: liveHost.bounds, to: bitmap)
            try! bitmap.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(name + ".png"))
        }
        liveWindow.orderOut(nil)
        store.items = []; store.selected = []; store.busy = false
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", NSAppearance.Name.darkAqua)] {
            application.appearance = NSAppearance(named: appearance)
            for scenario in ["not-searched", "no-updates", "scan-error"] {
                store.lastScan = scenario == "not-searched" ? nil : Date()
                store.lastScanFailures = scenario == "scan-error" ? 1 : 0
                snapshot(MainView(initialPage: .updates).environmentObject(store), to: directory.appendingPathComponent(name + "-" + scenario + ".png"))
            }
            store.lastScan = nil; store.lastScanFailures = 0
            snapshot(MainView().environmentObject(store), to: directory.appendingPathComponent(name + "-compact.png"), width: 940, height: 680)
        }
        print("UI previews: \(directory.path)")
    }
    private static func snapshot<V: View>(_ view: V, to url: URL, width: CGFloat = 1120, height: CGFloat = 800) {
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(x: -20000, y: 20000, width: width, height: height), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.contentView = host; window.orderFront(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        host.layoutSubtreeIfNeeded()
        let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        host.cacheDisplay(in: host.bounds, to: bitmap)
        try! bitmap.representation(using: .png, properties: [:])!.write(to: url)
        window.orderOut(nil)
    }
    /// Optional compositor captures: cacheDisplay does not include all glass layers.
    private static func captureWindowIfRequested(_ window: NSWindow, to url: URL) {
        guard CommandLine.arguments.contains("--capture-windows") else { return }
        NSApp.setActivationPolicy(.regular)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.7))
        let capture = Process()
        capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        capture.arguments = ["-x", "-o", "-l", String(window.windowNumber), url.path]
        do {
            try capture.run()
            capture.waitUntilExit()
            if capture.terminationStatus != 0 { print("Compositor capture unavailable: \(url.lastPathComponent)") }
        } catch { print("Compositor capture unavailable: \(error.localizedDescription)") }
    }

}
#endif
