import AppKit

public enum AdministratorPasswordPrompt {
    @MainActor public static func request(operation: String) -> String? {
        let application = NSApplication.shared
        if Bundle.main.bundleURL.pathExtension != "app" { application.setActivationPolicy(.accessory) }
        let alert = NSAlert()
        alert.messageText = "Mac Updater — autorisation sudo"
        alert.informativeText = "\(operation)\n\nSaisissez le mot de passe de votre compte macOS pour autoriser sudo. Il ne sera ni enregistré ni ajouté aux journaux."
        alert.addButton(withTitle: "Autoriser")
        alert.addButton(withTitle: "Annuler")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 360, height: 26))
        field.placeholderString = "Mot de passe macOS"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        application.activate(ignoringOtherApps: true)
        let timer = Timer(timeInterval: 120, repeats: false) { _ in NSApp.abortModal() }
        RunLoop.main.add(timer, forMode: .modalPanel)
        let response = alert.runModal()
        timer.invalidate()
        defer { field.stringValue = "" }
        guard response == .alertFirstButtonReturn, !field.stringValue.isEmpty else { return nil }
        return field.stringValue
    }
}
