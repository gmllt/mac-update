import AppKit
import Sparkle
import Darwin

@MainActor final class SparkleBridge: NSObject, NSApplicationDelegate, SPUUpdaterDelegate {
    var updater: SPUUpdater!
    var target: Bundle!
    var probe = true
    var allowAdmin = false
    var installing = false
    var originalBuild = ""
    var timer: Timer?
    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = Array(CommandLine.arguments.dropFirst())
        guard getuid() != 0, args.count >= 2, ["--probe", "--install"].contains(args[0]),
              args.count == 2 || (args.count == 3 && args[2] == "--allow-admin"),
              let bundle = Bundle(path: args[1]), bundle.bundleURL.pathExtension == "app",
              let feed = bundle.object(forInfoDictionaryKey: "SUFeedURL") as? String,
              URL(string: feed)?.scheme == "https",
              let key = bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String, !key.isEmpty else { finish(20, "Application ou flux Sparkle non vérifiable."); return }
        target = bundle; probe = args[0] == "--probe"; allowAdmin = args.contains("--allow-admin")
        originalBuild = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        let driver = SPUStandardUserDriver(hostBundle: bundle, delegate: nil)
        updater = SPUUpdater(hostBundle: bundle, applicationBundle: bundle, userDriver: driver, delegate: self)
        do { try updater.start() } catch { finish(20, error.localizedDescription); return }
        if probe { updater.checkForUpdateInformation() } else { updater.checkForUpdates() }
    }
    func updaterShouldPromptForPermissionToCheck(forUpdates updater: SPUUpdater) -> Bool { false }
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        if probe {
            let data = try! JSONSerialization.data(withJSONObject: ["version": item.versionString, "displayVersion": item.displayVersionString], options: .sortedKeys)
            FileHandle.standardOutput.write(data)
            finish(0)
        }
    }
    func updaterDidNotFindUpdate(_ updater: SPUUpdater) { finish(10, "Aucune mise à jour Sparkle compatible.") }
    func updater(_ updater: SPUUpdater, shouldProceedWithUpdate item: SUAppcastItem, updateCheck: SPUUpdateCheck) throws {
        if !probe && !allowAdmin {
            let path = target.bundleURL.path
            guard item.installationType == "application", FileManager.default.isWritableFile(atPath: path), FileManager.default.isWritableFile(atPath: target.bundleURL.deletingLastPathComponent().path) else {
                throw NSError(domain: "MacUpdaterSparkle", code: 21, userInfo: [NSLocalizedDescriptionKey: "Cette installation nécessite une autorisation administrateur explicite."])
            }
        }
    }
    func updater(_ updater: SPUUpdater, willInstallUpdate item: SUAppcastItem) { installing = true }
    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) { finish(20, error.localizedDescription) }
    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        if probe { finish(10); return }
        if let error { finish(20, error.localizedDescription); return }
        guard installing else { finish(11, "Mise à jour Sparkle annulée ou non installée."); return }
        let deadline = Date().addingTimeInterval(180)
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
            guard let self else { return }
            let info = NSDictionary(contentsOf: self.target.bundleURL.appendingPathComponent("Contents/Info.plist"))
            if let version = info?["CFBundleVersion"] as? String, version != self.originalBuild { self.finish(0, "Application Sparkle mise à jour.") }
            else if Date() > deadline { self.finish(20, "Installation Sparkle non confirmée ; vérifier l’application.") }
            }
        }
    }
    func finish(_ status: Int32, _ message: String = "") {
        if !message.isEmpty { FileHandle.standardError.write(Data((message + "\n").utf8)) }
        exit(status)
    }
}
MainActor.assumeIsolated {
    let delegate = SparkleBridge()
    if CommandLine.arguments.dropFirst().elementsEqual(["--self-test"]) {
        let selectors = ["updaterShouldPromptForPermissionToCheckForUpdates:", "updater:didFindValidUpdate:", "updater:shouldProceedWithUpdate:updateCheck:error:", "updater:didFinishUpdateCycleForUpdateCheck:error:"]
        guard selectors.allSatisfy({ delegate.responds(to: NSSelectorFromString($0)) }) else { exit(20) }
        print("Sparkle bridge: delegate checks passed")
        exit(0)
    }
    let application = NSApplication.shared
    application.setActivationPolicy(.accessory)
    application.delegate = delegate
    application.run()
}
