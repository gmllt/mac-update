import SwiftUI
import MacUpdaterCore

struct ScheduleSettingsView: View {
    @EnvironmentObject var store: AppStore
    @ViewState private var intervalUnit: Double = 60
    var body: some View {
        Toggle(L10n.text("Vérifier les mises à jour à l’ouverture"), isOn: $store.schedule.checkOnLaunch)
        Toggle(L10n.text("Activer les recherches planifiées"), isOn: $store.schedule.enabled)
        if store.schedule.enabled {
            Picker(L10n.text("Planification"), selection: $store.schedule.mode) {
                Text(L10n.text("Par intervalle")).tag(SearchSchedule.Mode.interval)
                Text(L10n.text("Par calendrier")).tag(SearchSchedule.Mode.calendar)
            }.pickerStyle(.segmented)
            if store.schedule.mode == .interval {
                HStack {
                    Text(L10n.text("Toutes les"))
                    TextField(L10n.text("Durée"), value: Binding(get: { store.schedule.intervalSeconds / intervalUnit }, set: { store.schedule.intervalSeconds = $0 * intervalUnit }), format: .number)
                        .labelsHidden().textFieldStyle(.roundedBorder).frame(width: 90)
                    Picker(L10n.text("Unité"), selection: $intervalUnit) {
                        Text(L10n.text("secondes")).tag(1.0)
                        Text(L10n.text("minutes")).tag(60.0)
                        Text(L10n.text("heures")).tag(3600.0)
                        Text(L10n.text("jours")).tag(86400.0)
                    }.labelsHidden().frame(width: 120)
                }
                if !store.schedule.intervalSeconds.isFinite || store.schedule.intervalSeconds < 1 {
                    Label(L10n.text("Choisissez un intervalle d’au moins une seconde."), systemImage: "exclamationmark.triangle").foregroundStyle(AppDesign.warning)
                }
            } else {
                ForEach($store.schedule.rules) { $rule in
                    CalendarRuleEditor(rule: $rule) { let id = rule.id; store.schedule.rules.removeAll { $0.id == id } }
                }
                Button(L10n.text("Ajouter un créneau"), systemImage: "plus") { store.schedule.rules.append(CalendarSearchRule()) }
            }
            if let next = store.nextAutomaticSearch {
                LabeledContent(L10n.text("Prochaine recherche")) { Text(next, format: .dateTime.weekday().day().month().hour().minute()) }
            } else {
                Text(L10n.text("Aucun prochain créneau valide.")).foregroundStyle(.secondary)
            }
        }
        Toggle(L10n.text("Me prévenir lorsque de nouvelles mises à jour sont disponibles"), isOn: Binding(get: { store.schedule.notifyOnUpdates }, set: { store.enableUpdateNotifications($0) }))
        Text(L10n.text("Upmantle doit rester ouverte, y compris dans la barre des menus. Une recherche manquée pendant la veille est rattrapée une seule fois au réveil. Aucune installation automatique."))
            .font(.caption).foregroundStyle(.secondary)
    }
}
private struct CalendarRuleEditor: View {
    @Binding var rule: CalendarSearchRule
    let remove: () -> Void
    @Environment(\.locale) private var locale
    private var time: Binding<Date> {
        Binding(get: { Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: rule.hour, minute: rule.minute)) ?? Date() }, set: {
            let components = Calendar.current.dateComponents([.hour, .minute], from: $0)
            rule.hour = components.hour ?? 9; rule.minute = components.minute ?? 0
        })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Toggle(L10n.text("Actif"), isOn: $rule.enabled).toggleStyle(.checkbox)
                Picker(L10n.text("Répétition"), selection: $rule.frequency) {
                    Text(L10n.text("Tous les jours")).tag(CalendarSearchRule.Frequency.daily)
                    Text(L10n.text("Chaque semaine")).tag(CalendarSearchRule.Frequency.weekly)
                    Text(L10n.text("Chaque mois")).tag(CalendarSearchRule.Frequency.monthly)
                    Text(L10n.text("Chaque année")).tag(CalendarSearchRule.Frequency.yearly)
                    Text(L10n.text("Une seule fois")).tag(CalendarSearchRule.Frequency.once)
                }.labelsHidden()
                if rule.frequency != .once { DatePicker(L10n.text("Heure"), selection: time, displayedComponents: .hourAndMinute).labelsHidden() }
                Spacer()
                Button(role: .destructive, action: remove) { Image(systemName: "minus.circle") }.buttonStyle(.borderless).help(L10n.text("Supprimer ce créneau"))
                    .accessibilityLabel(L10n.text("Supprimer ce créneau"))
            }
            if rule.frequency == .weekly {
                HStack(spacing: 8) {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                        Toggle(weekday(day), isOn: Binding(get: { rule.weekdays.contains(day) }, set: { if $0 { rule.weekdays.insert(day) } else { rule.weekdays.remove(day) } })).toggleStyle(.button)
                    }
                }
                if rule.weekdays.isEmpty { Text(L10n.text("Sélectionnez au moins un jour.")).font(.caption).foregroundStyle(AppDesign.warning) }
            }
            if rule.frequency == .monthly || rule.frequency == .yearly {
                Stepper(L10n.text("Jour du mois : %@", String(rule.day)), value: $rule.day, in: 1...31)
                if rule.frequency == .yearly {
                    Picker(L10n.text("Mois"), selection: $rule.month) {
                        ForEach(1...12, id: \.self) { month in Text(monthName(month)).tag(month) }
                    }
                }
                Text(L10n.text("Les dates et heures inexistantes sont ignorées. Les heures répétées ne sont exécutées qu’une fois.")).font(.caption).foregroundStyle(.secondary)
            }
            if rule.frequency == .once { DatePicker(L10n.text("Date et heure"), selection: $rule.date) }
        }.padding(.vertical, 8)
    }
    private func weekday(_ day: Int) -> String {
        let formatter = DateFormatter(); formatter.locale = locale
        return formatter.shortWeekdaySymbols[day - 1]
    }
    private func monthName(_ month: Int) -> String {
        let formatter = DateFormatter(); formatter.locale = locale
        return formatter.monthSymbols[month - 1]
    }
}
