import SwiftUI
import MacUpdaterCore

struct LoginItemSettingsView: View {
    @ObservedObject var controller: SystemPreferencesController
    var body: some View {
        Toggle(L10n.text("Ouvrir Upmantle à l’ouverture de session"), isOn: Binding(
            get: { controller.loginItem == .enabled },
            set: { enabled in Task { await controller.setLaunchAtLogin(enabled) } }
        )).disabled(controller.isWorking || controller.loginItem == .unavailable)
        Label(L10n.text(status), systemImage: controller.loginItem == .enabled ? "checkmark.circle" : controller.loginItem == .requiresApproval ? "exclamationmark.circle" : "info.circle")
            .font(.caption).foregroundStyle(controller.loginItem == .requiresApproval ? AppDesign.warning : Color.secondary)
        HStack {
            Button(L10n.text("Réglages d’ouverture de session…"), systemImage: "arrow.up.right") { controller.openLoginItemSettings() }
            if controller.loginItem == .requiresApproval {
                Button(L10n.text("Annuler la demande")) { Task { await controller.setLaunchAtLogin(false) } }.disabled(controller.isWorking)
            }
        }
        if controller.lastErrorArea == .loginItems, let message = controller.lastError {
            Text(L10n.display(message)).font(.caption).foregroundStyle(AppDesign.warning).textSelection(.enabled)
        }
    }
    private var status: String {
        switch controller.loginItem {
        case .enabled: return "Activé et confirmé par macOS."
        case .notRegistered: return "Désactivé dans macOS."
        case .requiresApproval: return "Validation requise dans Réglages Système. Le lancement n’est pas encore autorisé."
        case .notFound: return "macOS ne retrouve pas cet élément. Vérifiez les réglages d’ouverture de session."
        case .unavailable: return "Installez Upmantle dans Applications pour gérer l’ouverture de session."
        }
    }
}

struct NotificationSettingsView: View {
    @EnvironmentObject var store: AppStore
    @ObservedObject var controller: SystemPreferencesController
    var body: some View {
        LabeledContent(L10n.text("Autorisation macOS")) {
            Text(L10n.text(status)).foregroundStyle(controller.notifications.permission == .denied ? AppDesign.warning : Color.secondary)
        }
        Toggle(L10n.text("Notifications de fin d’opération"), isOn: Binding(get: { store.notifications }, set: { store.enableNotifications($0) }))
            .disabled(controller.isWorking)
        Toggle(L10n.text("Me prévenir lorsque de nouvelles mises à jour sont disponibles"), isOn: Binding(get: { store.schedule.notifyOnUpdates }, set: { store.enableUpdateNotifications($0) }))
            .disabled(controller.isWorking)
        if controller.notifications.canNotify && !controller.notifications.alertsEnabled {
            Text(L10n.text("Les bannières sont désactivées dans macOS. Les notifications peuvent rester silencieuses dans le centre de notifications."))
                .font(.caption).foregroundStyle(.secondary)
        }
        if controller.notifications.permission == .denied {
            Text(L10n.text("Vos choix sont conservés. Autorisez Upmantle dans les réglages des notifications pour les recevoir."))
                .font(.caption).foregroundStyle(.secondary)
        }
        HStack {
            if controller.notifications.permission == .notDetermined {
                Button(L10n.text("Autoriser les notifications…")) { Task { await controller.ensureNotificationPermission() } }.disabled(controller.isWorking)
            }
            Button(L10n.text("Réglages des notifications…"), systemImage: "arrow.up.right") { controller.openNotificationSettings() }
            Button(L10n.text("Tester"), systemImage: "bell") { Task { await controller.sendTestNotification() } }
                .disabled(controller.isWorking || !controller.notifications.canNotify)
                .help(L10n.text("Envoyer une notification de test"))
                .accessibilityLabel(L10n.text("Envoyer une notification de test"))
            Spacer()
            Button(L10n.text("Vérifier l’état"), systemImage: "arrow.clockwise") { Task { await controller.refresh() } }.disabled(controller.isWorking || controller.isRefreshing)
            if controller.isWorking || controller.isRefreshing { ProgressView().controlSize(.small) }
        }
        if controller.testNotificationSubmitted {
            Text(L10n.text("Notification de test transmise à macOS. Si elle n’apparaît pas, vérifiez les bannières et le mode Concentration."))
                .font(.caption).foregroundStyle(.secondary)
        }
        if let date = controller.lastVerified {
            Text(L10n.text("État relu dans macOS : %@", date.formatted(.dateTime.hour().minute().second().locale(Locale(identifier: L10n.currentLanguage))))).font(.caption).foregroundStyle(.secondary)
        }
        if controller.lastErrorArea == .notifications, let message = controller.lastError {
            Text(L10n.display(message)).font(.caption).foregroundStyle(AppDesign.warning).textSelection(.enabled)
        }
    }
    private var status: String {
        switch controller.notifications.permission {
        case .unknown: return "À vérifier dans l’application installée"
        case .notDetermined: return "Non demandée"
        case .denied: return "Refusée dans macOS"
        case .authorized: return "Autorisée dans macOS"
        case .provisional: return "Autorisée silencieusement"
        }
    }
}
