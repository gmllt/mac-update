import AppKit

public enum AdministratorPasswordPrompt {
    @MainActor public static func request(operation: String, volumeOwner: Bool = false) -> String? {
        let application = NSApplication.shared
        if Bundle.main.bundleURL.pathExtension != "app" { application.setActivationPolicy(.accessory) }
        let alert = NSAlert()
        alert.messageText = volumeOwner ? "Upmantle — mise à jour Apple" : "Upmantle — autorisation sudo"
        alert.informativeText = volumeOwner
            ? "\(operation)\n\nApple demande le mot de passe de votre compte macOS propriétaire du volume. Touch ID ne remplace pas cette autorisation. Le mot de passe est transmis directement à l’outil Apple, sans enregistrement ni journalisation."
            : "\(operation)\n\nSaisissez le mot de passe de votre compte macOS pour autoriser sudo. Il ne sera ni enregistré ni ajouté aux journaux."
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
