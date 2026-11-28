import SwiftUI
import AppKit
import MacUpdaterCore

typealias ViewState<Value> = SwiftUI.State<Value>

enum Page: String, CaseIterable, Identifiable {
    case dashboard = "Tableau de bord", updates = "Mises à jour", cleanup = "Nettoyage", brewfile = "Brewfile", history = "Historique", settings = "Paramètres"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .updates: return "arrow.down.circle"
        case .cleanup: return "sparkles"
        case .brewfile: return "doc.text"
        case .history: return "clock"
        case .settings: return "gearshape"
        }
    }
}
func bytes(_ value: Int64?) -> String { value.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .binary) } ?? "Indisponible" }
struct MainView: View {
    @EnvironmentObject var store: AppStore
    @ViewState<Page?> private var page: Page? = .dashboard
    @ViewState<Bool> private var showLogs = false
    init(initialPage: Page = .dashboard, logsInitiallyVisible: Bool = false) {
        _page = ViewState(wrappedValue: initialPage)
        _showLogs = ViewState(wrappedValue: logsInitiallyVisible)
    }
    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    BrandMark(size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Upmantle").font(.headline)
                        Text("Votre Mac, simplement.").font(.caption2).foregroundStyle(.secondary)
                    }
                }.padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 24)
                List(Page.allCases, selection: $page) { item in
                    Label(item.rawValue, systemImage: item.icon)
                        .padding(.vertical, 4).tag(item)
                }.listStyle(.sidebar)
            }.navigationSplitViewColumnWidth(min: 215, ideal: 230)
            VStack(alignment: .leading, spacing: 4) {
                Label("Exécution locale", systemImage: "lock.shield")
                Text("Autorisations à la demande").font(.caption).foregroundStyle(.secondary)
            }.font(.caption).padding()
        } detail: {
            VStack(spacing: 0) {
                Group {
                    switch page ?? .dashboard {
                    case .dashboard: DashboardView { page = $0 }
                    case .updates: UpdatesView()
                    case .cleanup: CleanupView()
                    case .brewfile: BrewfileView()
                    case .history: HistoryView()
                    case .settings: SettingsView()
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                RunPanel(showLogs: $showLogs).background(.bar)
            }
            .navigationTitle((page ?? .dashboard).rawValue)
            .toolbar {
                ToolbarItem {
                    Button { Task { await store.scan() } } label: { Label("Rechercher", systemImage: "arrow.clockwise") }.disabled(store.busy)
                }
            }
        }
        .frame(minWidth: 940, minHeight: 680)
        .tint(AppDesign.accent)
        .groupBoxStyle(AppCardStyle())
        .background { WorkspaceBackground() }
        .sheet(isPresented: $store.confirmUpdates) { UpdateConfirmation().environmentObject(store) }
        .sheet(isPresented: $store.confirmCleanup) { CleanupConfirmation().environmentObject(store) }
        .alert("Upmantle", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) { Button("OK") { store.error = nil } } message: { Text(store.error ?? "") }
    }
}
struct StatCard: View {
    let title: String, value: String, icon: String
    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.system(size: 17, weight: .medium)).foregroundStyle(AppDesign.accent)
                    .frame(width: 30, height: 30).background(AppDesign.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                Text(value).font(.system(size: 24, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                Text(title).font(.caption).foregroundStyle(.secondary).frame(height: 30, alignment: .topLeading)
            }.frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
        }
    }
}
struct DashboardView: View {
    @EnvironmentObject var store: AppStore
    @ViewState private var showSources = false
    var navigate: (Page) -> Void = { _ in }
    private var detected: Int { store.managers.filter { $0.path != nil }.count }
    private var updateTitle: String {
        if store.busy { return "Une opération est en cours." }
        if store.lastScan == nil { return "Un Mac à jour, l’esprit tranquille." }
        if store.lastScanFailures > 0 { return "Votre recherche mérite un coup d’œil." }
        return store.updatesCount == 0 ? "Aucune mise à jour détectée." : "\(store.updatesCount) mise\(store.updatesCount > 1 ? "s" : "") à jour disponible\(store.updatesCount > 1 ? "s" : "")."
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PageIntro(title: "Bonjour !", subtitle: "Prenez soin de votre Mac, simplement.")
                VStack(alignment: .leading, spacing: 18) {
                    FeatureIcon(symbol: "arrow.down.circle", size: 42)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(updateTitle).font(.system(size: 25, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                        Text(store.lastScanFailures > 0 ? "Certaines sources n’ont pas pu être vérifiées. Retrouvez les détails dans les mises à jour." : "Vos applications et vos outils, réunis au même endroit.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        Button { Task { await store.scan() } } label: {
                            Label(store.lastScan == nil ? "Vérifier les mises à jour" : "Vérifier à nouveau", systemImage: "arrow.clockwise")
                        }.primaryAction().controlSize(.large).disabled(store.busy)
                        if !store.updatable.isEmpty {
                            Button("Tout mettre à jour…") { store.prepareUpdates(all: true) }
                                .secondaryAction().disabled(store.busy)
                        }
                        if store.lastScan != nil {
                            Button("Voir les résultats") { navigate(.updates) }.buttonStyle(.link)
                        }
                    }
                    if let date = store.lastScan {
                        Text("Dernière vérification : \(date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(24).softCard()
                HStack(alignment: .top, spacing: 16) {
                    QuickAccessCard(title: "Un peu d’espace en plus", subtitle: "Faites le ménage dans les caches, en toute simplicité.", detail: "\(bytes(store.diskFree)) disponibles", symbol: "sparkles", actionTitle: "Préparer un nettoyage") { navigate(.cleanup) }
                    QuickAccessCard(title: "Votre sélection de logiciels", subtitle: "Retrouvez les applications et outils de votre Brewfile.", detail: store.brewURL == nil ? "Aucun Brewfile détecté" : "\(BrewfileReader.entries(store.brewText).count) logiciels déclarés", symbol: "doc.text", actionTitle: "Consulter le Brewfile") { navigate(.brewfile) }
                }
                DisclosureGroup(isExpanded: $showSources) {
                    VStack(spacing: 0) {
                        ForEach(store.managers) { state in
                            ManagerSourceRow(state: state, summary: sourceSummary(state))
                            if state.id != store.managers.last?.id { Divider() }
                        }
                    }.padding(.top, 12)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "shippingbox").foregroundStyle(AppDesign.accent)
                        Text("Sources de mises à jour").font(.callout.weight(.medium))
                        Spacer()
                        Text("\(detected) détectées").font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(16).softCard()
            }.padding(AppDesign.pageInset).frame(maxWidth: 1040, alignment: .leading).frame(maxWidth: .infinity)
        }
    }
    private func sourceSummary(_ state: ManagerState) -> String {
        if state.path == nil { return "Non disponible" }
        if state.detail.hasPrefix("Échec") { return "Erreur de recherche" }
        if state.detail.contains("recherche à effectuer") { return "Détecté · À rechercher" }
        if store.lastScan != nil {
            let count = store.items.filter { $0.manager == state.manager && !$0.maintenance }.count
            if count > 0 { return "Détecté · \(count) mise\(count > 1 ? "s" : "") à jour" }
            let maintenance = store.items.filter { $0.manager == state.manager && $0.maintenance }.count
            if maintenance > 0 { return "\(maintenance) opération\(maintenance > 1 ? "s" : "") disponible\(maintenance > 1 ? "s" : "")" }
            if state.detail == "0 mise(s) à jour · 0 maintenance(s)" { return "Détecté · À jour" }
        }
        return state.detail.replacingOccurrences(of: "Détecté · ", with: "")
    }
}

/// Compact source list; implementation details remain one click away.
private struct ManagerSourceRow: View {
    let state: ManagerState
    let summary: String
    @ViewState private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var icon: String {
        switch state.manager {
        case .mas: return "a.square"
        case .vscode, .intellij: return "curlybraces"
        case .macOS: return "desktopcomputer"
        case .sparkle: return "sparkles"
        case .rustup: return "gearshape.2"
        case .claude: return "bubble.left.and.bubble.right"
        default: return "shippingbox"
        }
    }
    private var failed: Bool { state.detail.hasPrefix("Échec") }
    private var upToDate: Bool { state.path != nil && summary.localizedCaseInsensitiveContains("à jour") && !summary.localizedCaseInsensitiveContains("mise") }
    private var color: Color {
        state.path == nil ? .secondary : failed ? AppDesign.error : upToDate ? AppDesign.success : AppDesign.accent
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : AppDesign.motion) { expanded.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: icon).font(.system(size: 15)).foregroundStyle(state.path == nil ? Color.secondary : AppDesign.accent).frame(width: 22)
                    Text(state.manager.title).font(.callout.weight(.medium)).foregroundStyle(.primary)
                    Spacer(minLength: 12)
                    if upToDate { Image(systemName: "checkmark.circle.fill").foregroundStyle(AppDesign.success).accessibilityHidden(true) }
                    Text(summary).font(.caption).foregroundStyle(color).lineLimit(1)
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                }.padding(.horizontal, 8).padding(.vertical, 11).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("\(state.manager.title), \(summary), détails")
            if expanded {
                VStack(alignment: .leading, spacing: 6) {
                    Text(state.detail).font(.caption).foregroundStyle(.secondary)
                    if let path = state.path { Text(path).font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 42).padding(.bottom, 12)
            }
        }
    }
}
private enum UpdateCategory: String, CaseIterable, Identifiable {
    case all = "Tout", applications = "Applications", formulae = "Formules", extensions = "Extensions", apple = "Apple", tools = "Outils"
    var id: Self { self }
    func includes(_ item: Candidate) -> Bool {
        switch self {
        case .all: return true
        case .applications: return item.kind == "cask" || item.manager == .mas || item.manager == .sparkle
        case .formulae: return item.manager == .brew && item.kind == "formula"
        case .extensions: return item.manager == .vscode || item.manager == .intellij
        case .apple: return item.isAppleUpdate
        case .tools: return item.maintenance && item.manager != .vscode && item.manager != .intellij
        }
    }
}
struct UpdatesView: View {
    @EnvironmentObject var store: AppStore
    @ViewState<String> private var query = ""
    @ViewState<UpdateCategory> private var category = .all
    var filtered: [Candidate] {
        store.items.filter { category.includes($0) && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.manager.title.localizedCaseInsensitiveContains(query)) }
    }
    private var canInstall: Bool { !store.busy && store.items.contains { store.selected.contains($0.id) && store.policy.reason($0) == nil } }
    var body: some View {
        GeometryReader { geometry in
        VStack(alignment: .leading, spacing: 18) {
            PageIntro(title: "Mises à jour", subtitle: "Recherchez et installez les dernières versions de vos applications et outils.")
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Rechercher un logiciel…", text: $query).textFieldStyle(.plain)
            }.frame(height: 18).padding(10).softCard().disabled(store.busy)
            HStack(spacing: 10) {
                if store.items.isEmpty {
                    Button("Rechercher les mises à jour") { Task { await store.scan() } }.primaryAction().disabled(store.busy)
                } else {
                    Button("Rechercher à nouveau") { Task { await store.scan() } }.secondaryAction().disabled(store.busy)
                }
                Button("Actualiser les sources") { Task { await store.refreshMetadata() } }.secondaryAction().disabled(store.busy || store.environment.resolve("brew") == nil)
                Spacer(minLength: 0)
                Menu {
                    Button("Sélectionner les mises à jour") { store.selected = Set(store.updatable.map(\.id)) }
                    Button("Tout désélectionner") { store.selected = [] }
                } label: { Label("Sélection", systemImage: "checklist") }.fixedSize().disabled(store.busy)
            }
            HStack {
                Picker("Afficher", selection: $category) { ForEach(UpdateCategory.allCases) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented).labelsHidden()
            }
            if filtered.isEmpty {
                ContentUnavailableView {
                    Label(emptyTitle, systemImage: query.isEmpty ? "shippingbox" : "magnifyingglass")
                } description: {
                    Text(emptyDescription)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    candidateSection("Mises à jour disponibles", items: filtered.filter { !$0.maintenance && !$0.isAppleUpdate })
                    candidateSection("Mises à jour Apple · macOS et Xcode", items: filtered.filter { $0.isAppleUpdate })
                    candidateSection("Extensions et plugins", items: filtered.filter { $0.manager == .vscode || $0.manager == .intellij })
                    candidateSection("Autres actualisations", items: filtered.filter { $0.maintenance && $0.manager != .vscode && $0.manager != .intellij })
                }.listStyle(.inset).scrollContentBackground(.hidden).frame(minHeight: 80, maxHeight: .infinity).softCard()
            }
            HStack {
                if !store.items.isEmpty {
                    Button("Installer la sélection…") { store.prepareUpdates() }.primaryAction().disabled(!canInstall)
                    Text("\(store.selected.count) sélectionnée(s)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Réglages macOS", systemImage: "arrow.up.right") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!) }.secondaryAction()
            }
            DisclosureGroup("À propos de la recherche") {
                Text("Actualisez les sources Homebrew pour obtenir leurs dernières informations. Les actions sans comparaison de version restent identifiées dans les détails.").font(.caption).foregroundStyle(.secondary)
            }.font(.caption)
        }.padding(AppDesign.pageInset).frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
        }
    }
    private var emptyTitle: String {
        if !query.isEmpty { return "Aucun logiciel trouvé" }
        if !store.items.isEmpty { return "Aucun élément dans cette catégorie" }
        if store.busy { return "Recherche en cours…" }
        if store.lastScan != nil && store.lastScanFailures > 0 { return "Recherche incomplète" }
        return store.lastScan == nil ? "Recherchons vos mises à jour" : "Aucune mise à jour disponible"
    }
    private var emptyDescription: String {
        if !query.isEmpty { return "Essayez un autre nom ou une autre source." }
        if !store.items.isEmpty { return "Choisissez Tout pour retrouver l’ensemble des résultats." }
        if store.busy { return "Les résultats apparaîtront au fil de la recherche." }
        if store.lastScan != nil && store.lastScanFailures > 0 { return "Certaines sources n’ont pas pu être vérifiées. Consultez le journal et relancez la recherche." }
        return store.lastScan == nil ? "Lancez une recherche pour vérifier les dernières versions de vos logiciels." : "La recherche est terminée. Consultez le tableau de bord pour vérifier l’état de chaque source."
    }
    @ViewBuilder private func candidateSection(_ title: String, items: [Candidate]) -> some View {
        if !items.isEmpty { Section(title) { ForEach(items) { CandidateRow(item: $0) } } }
    }
}
struct CandidateRow: View {
    @EnvironmentObject var store: AppStore
    let item: Candidate
    var body: some View {
        let blocked = store.policy.reason(item)
        HStack(alignment: .top, spacing: 12) {
            Toggle("Sélectionner \(item.name)", isOn: Binding(get: { store.selected.contains(item.id) }, set: { if $0 { store.selected.insert(item.id) } else { store.selected.remove(item.id) } })).labelsHidden().toggleStyle(.checkbox).disabled(store.busy || blocked != nil)
            Image(systemName: item.maintenance ? "arrow.triangle.2.circlepath" : "app.dashed")
                .font(.system(size: 16)).foregroundStyle(AppDesign.accent)
                .frame(width: 34, height: 34).background(AppDesign.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(item.name).font(.headline)
                    Text(item.manager.title).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    let status = store.statuses[item.id]
                    if let status { StatusBadge(title: status, status: VisualStatus(status)) }
                    else if blocked != nil { StatusBadge(title: "À autoriser", status: .warning) }
                }
                if !item.current.isEmpty || !item.latest.isEmpty { Text(item.current + (item.latest.isEmpty ? "" : " → " + item.latest)).font(.caption).foregroundStyle(.secondary) }
                DisclosureGroup("Détails") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(item.manager.title) · \(item.kind)")
                        if let blocked { Label(blocked, systemImage: "lock") }
                        if !item.note.isEmpty { Text(item.note) }
                        if let command = item.command { Text(command.display).font(.system(.caption, design: .monospaced)) }
                    }.font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                }.font(.caption).foregroundStyle(.secondary)
            }
        }.padding(.vertical, 10)
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
}
struct CleanupView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppDesign.gap) {
                PageIntro(title: "Nettoyage", subtitle: "Supprimez les caches devenus inutiles, à votre rythme.")
                HStack {
                    StatCard(title: "Disponible", value: bytes(store.diskFree), icon: "internaldrive")
                    StatCard(title: "Variation du dernier nettoyage", value: bytes(store.recovered), icon: "arrow.up.right")
                }
                Picker("Mode", selection: $store.cleanupDeep) { Text("Standard").tag(false); Text("Approfondi").tag(true) }.pickerStyle(.segmented)
                DisclosureGroup("Caches concernés et détails") {
                GroupBox(store.cleanupDeep ? "Nettoyage approfondi" : "Nettoyage standard") {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(store.cleanupDeep ? "Tous les téléchargements Homebrew en cache" : "Téléchargements Homebrew en cache de plus de 7 jours", systemImage: "shippingbox")
                        ForEach(store.cleanupPlan) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                Label(item.name, systemImage: "checkmark.circle").font(.callout)
                                DisclosureGroup("Détails") { Text(item.command?.display ?? "").font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary).textSelection(.enabled) }.font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                }
                }.font(.callout).padding(16).softCard()
                DisclosureGroup("Que va-t-il se passer ?") {
                Text(store.cleanupDeep ? "Le mode approfondi supprime aussi les caches de modules et de fuzzing Go et vide les caches NPM et uv. Des téléchargements et compilations seront nécessaires lors des prochains usages." : "Le mode standard vérifie le cache NPM, vide les caches de compilation et de tests Go, purge pip et élague uv. uv peut retirer ses environnements de projet centralisés, qu’il recréera à la demande.")
                    .foregroundStyle(.secondary)
                }.font(.callout)
                Label("Vos fichiers personnels, machines virtuelles et modèles restent en place.", systemImage: "lock.shield").font(.callout)
                Button("Prévisualiser le nettoyage…") { store.previewCleanup() }.primaryAction()
                Text("La variation d’espace est mesurée sur le volume ; elle peut inclure l’activité d’autres applications et être négative.").font(.caption).foregroundStyle(.secondary)
            }.padding(AppDesign.pageInset).disabled(store.busy)
        }
    }
}
struct BrewfileView: View {
    @EnvironmentObject var store: AppStore
    private var entries: [BrewEntry] { BrewfileReader.entries(store.brewText) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppDesign.gap) {
                PageIntro(title: "Votre Brewfile", subtitle: "Votre sélection d’applications et d’outils, au même endroit.")
                HStack(spacing: 14) {
                    FeatureIcon(symbol: "doc.text", size: 42)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(store.brewURL == nil ? "Aucun Brewfile détecté" : "\(entries.count) logiciels déclarés").font(.headline)
                        Text("Votre fichier reste sous votre contrôle.").font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Ouvrir le fichier") { if let url = store.brewURL { NSWorkspace.shared.open(url) } }
                        .primaryAction().disabled(store.brewURL == nil)
                }.padding(20).softCard()
                if !entries.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                            HStack(spacing: 12) {
                                Image(systemName: entry.type == "cask" || entry.type == "mas" ? "app" : "shippingbox").foregroundStyle(AppDesign.accent).frame(width: 22)
                                Text(entry.name).font(.callout.weight(.medium)).textSelection(.enabled)
                                Spacer()
                                Text(entry.type).font(.caption).foregroundStyle(.secondary)
                            }.padding(.vertical, 11)
                            if index < entries.count - 1 { Divider() }
                        }
                    }.padding(.horizontal, 16).softCard()
                }
                DisclosureGroup("Fichier et informations techniques") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(store.brewURL?.path ?? "Brewfile global introuvable").font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                        Text(store.brewText.isEmpty ? "Aucun contenu à afficher." : store.brewText).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                        Text("Lecture seule. Le Ruby du Brewfile et ses hooks ne sont jamais exécutés. Les déclarations Go alimentent les actions de maintenance ; les autres paquets sont détectés via leurs gestionnaires.").font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
                }.padding(16).softCard()
                Button("Relire le Brewfile", systemImage: "arrow.clockwise") { store.detect() }.secondaryAction().disabled(store.busy)
            }.padding(AppDesign.pageInset)
        }
    }
}
struct HistoryView: View {
    @EnvironmentObject var store: AppStore
    @ViewState<String> private var query = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageIntro(title: "Historique", subtitle: "Gardez une trace de vos mises à jour et nettoyages.")
            HStack { TextField("Filtrer l’historique", text: $query).textFieldStyle(.roundedBorder); Button("Ouvrir les journaux") { NSWorkspace.shared.open(store.logs) } }
            List(store.history.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }) { record in
                HStack(alignment: .top) {
                    Image(systemName: record.status == 0 ? "checkmark.circle.fill" : record.status == 125 ? "exclamationmark.triangle.fill" : "xmark.octagon.fill")
                        .foregroundStyle(record.status == 0 ? AppDesign.success : record.status == 125 ? AppDesign.warning : AppDesign.error).frame(width: 24)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(record.title).font(.headline)
                        Text("\(record.date.formatted(date: .abbreviated, time: .shortened)) · \(Int(record.duration)) s").font(.caption).foregroundStyle(.secondary)
                        DisclosureGroup("Détails de l’opération") {
                            Text(record.command).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                            Text("Code de sortie : \(record.status)").font(.caption).foregroundStyle(.secondary)
                        }.font(.caption).foregroundStyle(.secondary)
                        if let delta = record.diskDelta { Text("Variation d’espace : \(bytes(delta))").font(.caption) }
                    }
                    Spacer()
                    Button("Journal") { NSWorkspace.shared.open(URL(fileURLWithPath: record.logFile)) }
                }.padding(.vertical, 5)
            }.listStyle(.inset).scrollContentBackground(.hidden).softCard().overlay { if store.history.isEmpty { ContentUnavailableView("Aucune opération", systemImage: "clock") } }
        }.padding(AppDesign.pageInset)
    }
}
struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageIntro(title: "Paramètres", subtitle: "Personnalisez Upmantle, ses autorisations et la protection de votre Mac.")
                .padding(.horizontal, AppDesign.pageInset).padding(.top, AppDesign.pageInset)
            Form {
                Section {
                    Picker("Apparence", selection: $store.appearance) { Text("Système (automatique)").tag("system"); Text("Clair").tag("light"); Text("Sombre").tag("dark") }
                    Text("Le mode Système suit les changements d’apparence de macOS, sans redémarrage.").font(.caption).foregroundStyle(.secondary)
                    Toggle("Notifications de fin d’opération", isOn: Binding(get: { store.notifications }, set: { store.enableNotifications($0) }))
                    Text("Fermer la fenêtre laisse l’application accessible dans la barre des menus. Les recherches et mises à jour sont déclenchées manuellement.").font(.caption).foregroundStyle(.secondary)
                } header: { SettingsHeading(title: "Application", symbol: "macwindow") }
                Section {
                    Toggle("Autoriser les demandes de droits administrateur", isOn: $store.allowSudo)
                    Text("Les installations Homebrew, App Store et Apple pourront demander une authentification lorsque nécessaire. Les mises à jour macOS nécessitent le mot de passe du propriétaire du volume. Touch ID est proposé par macOS s’il est configuré pour sudo ; sinon une fenêtre permet de saisir le mot de passe. Les exclusions restent actives.").font(.caption).foregroundStyle(.secondary)
                } header: { SettingsHeading(title: "Autorisations administrateur", symbol: "lock") }
                Section {
                    Text("Les composants de sécurité et VPN connus sont toujours bloqués. Ajoutez les noms des autres logiciels gérés par votre entreprise ci-dessous, un motif par ligne. Les applications graphiques (dont Sparkle) restent bloquées tant que leur identifiant exact n’est pas autorisé.").font(.callout)
                    Text("Exclusions supplémentaires").font(.headline)
                    TextEditor(text: $store.exclusionsText).font(.system(.callout, design: .monospaced)).frame(height: 70).padding(6).background(AppDesign.surface, in: RoundedRectangle(cornerRadius: 6)).overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(AppDesign.separator, lineWidth: 0.5) }
                    Text("Applications vérifiées comme non gérées (identifiants exacts, un par ligne)").font(.headline)
                    TextEditor(text: $store.approvedText).font(.system(.callout, design: .monospaced)).frame(height: 70).padding(6).background(AppDesign.surface, in: RoundedRectangle(cornerRadius: 6)).overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(AppDesign.separator, lineWidth: 0.5) }
                    Text("Exemple : brew:cask:rectangle. Pour mas et Sparkle, copiez l’identifiant affiché dans Mises à jour. Une autorisation ne contourne jamais les exclusions sensibles, les contrôles de dépendances et les restrictions d’installateur.").font(.caption).foregroundStyle(.secondary)
                } header: { SettingsHeading(title: "Protection de votre Mac", symbol: "shield.lefthalf.filled") }
                Section {
                    DisclosureGroup("Options avancées · outils et environnement") {
                        TextField("Dossiers PATH supplémentaires (séparés par :)", text: $store.additionalPATH)
                        Text("Chemins absolus uniquement. Les dossiers courants de Homebrew, NPM, Go, Rust et ~/.local/bin sont détectés sans charger .zshrc.").font(.caption).foregroundStyle(.secondary)
                        Button("Redétecter les outils") { store.detect() }
                        LabeledContent("Brewfile", value: store.brewURL?.path ?? "Absent")
                        DisclosureGroup("PATH effectif") { Text(store.environment.values["PATH"] ?? "").font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
                    }
                } header: { SettingsHeading(title: "Environnement", symbol: "laptopcomputer") }
            }.formStyle(.grouped).scrollContentBackground(.hidden).disabled(store.busy)
        }
    }
}
struct UpdateConfirmation: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Confirmer \(store.pending.count) opération(s)").font(.title2.bold())
            Text("Les logiciels sélectionnés seront modifiés. Les contrôles de sécurité seront répétés avant chaque commande ; un échec n’arrêtera pas la suite.")
            if store.pending.contains(where: { $0.manager == .macOS }) {
                Label("Les mises à jour Apple sont installées après les autres logiciels. Un mot de passe propriétaire peut être requis.", systemImage: "apple.logo").font(.callout)
                Toggle("Autoriser l’authentification nécessaire aux mises à jour Apple", isOn: $store.allowSudo)
                HStack {
                    Toggle("J’accepte les conditions de licence Apple pour ces mises à jour", isOn: $store.agreeToAppleLicense)
                    Link("Lire", destination: URL(string: "https://www.apple.com/legal/sla/")!)
                }
                Toggle("Autoriser le redémarrage automatique du Mac si nécessaire", isOn: $store.restartAfterUpdates)
                Text("En activant cette option, vous autorisez Apple à fermer les applications et redémarrer. Enregistrez vos documents avant de confirmer.").font(.caption).foregroundStyle(.secondary)
            }
            if store.allowSudo { Label("Des droits administrateur pourront être demandés pour les applications sélectionnées.", systemImage: "lock.shield").font(.callout) }
            ScrollView { VStack(alignment: .leading, spacing: 12) { ForEach(store.pending) { item in
                VStack(alignment: .leading) { Text(item.name).font(.headline); Text(item.command?.display ?? "").font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
            } } }.frame(maxHeight: 300)
            HStack { Spacer(); Button("Annuler", role: .cancel) { store.confirmUpdates = false }; Button("Exécuter") { store.confirmUpdates = false; Task { await store.executePending() } }.primaryAction() }
        }.padding(AppDesign.pageInset).frame(width: 620)
    }
}
struct CleanupConfirmation: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Confirmer le nettoyage").font(.title2.bold())
            Text("Les caches supprimés ne passent pas par la Corbeille. Des téléchargements ou compilations pourront être nécessaires ensuite.")
            Text("Homebrew : \(store.cacheFiles.count) fichier(s), \(bytes(store.cacheFiles.reduce(0) { $0 + $1.size }))").font(.headline)
            ScrollView { VStack(alignment: .leading, spacing: 8) {
                ForEach(store.cacheFiles, id: \.url) { file in Text(file.url.path).font(.system(.caption, design: .monospaced)) }
                ForEach(store.cleanupPlan) { item in Text(item.command?.display ?? "").font(.system(.caption, design: .monospaced)) }
            }.frame(maxWidth: .infinity, alignment: .leading) }.frame(maxHeight: 300)
            Text("La taille des caches gérés par commande n’est pas estimée. Seuls les fichiers Homebrew listés et les commandes affichées seront traités.").font(.caption).foregroundStyle(.secondary)
            HStack { Spacer(); Button("Annuler", role: .cancel) { store.confirmCleanup = false }; Button("Supprimer les caches", role: .destructive) { store.confirmCleanup = false; Task { await store.clean() } }.primaryAction() }
        }.padding(AppDesign.pageInset).frame(width: 640)
    }
}

private extension Candidate {
    var isAppleUpdate: Bool { manager == .macOS || (manager == .mas && kind == "497799835") }
}
