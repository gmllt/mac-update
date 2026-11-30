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
func bytes(_ value: Int64?) -> String { value.map { $0.formatted(.byteCount(style: .binary).locale(Locale(identifier: L10n.currentLanguage))) } ?? L10n.text("Indisponible") }
struct MainView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.openWindow) private var openWindow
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
                        Text(L10n.text("Votre Mac, simplement.")).font(.caption2).foregroundStyle(.secondary)
                    }
                }.padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 24)
                List(Page.allCases, selection: $page) { item in
                    Label(L10n.text(item.rawValue), systemImage: item.icon)
                        .padding(.vertical, 4).tag(item)
                }.listStyle(.sidebar)
            }.navigationSplitViewColumnWidth(min: 215, ideal: 230)
            VStack(alignment: .leading, spacing: 4) {
                Label(L10n.text("Exécution locale"), systemImage: "lock.shield")
                Text(L10n.text("Autorisations à la demande")).font(.caption).foregroundStyle(.secondary)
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
            .navigationTitle(L10n.text((page ?? .dashboard).rawValue))
            .toolbar {
                ToolbarItem {
                    Button { Task { await store.scan() } } label: { Label(L10n.text("Rechercher"), systemImage: "arrow.clockwise") }.disabled(store.busy)
                }
            }
        }
        .frame(minWidth: 940, minHeight: 680)
        // Refresh native split-view layout without resetting MainView navigation state.
        .id(store.languagePreference)
        .tint(AppDesign.accent)
        .groupBoxStyle(AppCardStyle())
        .background { WorkspaceBackground() }
        .onAppear { AppRuntime.openMainWindow = { openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true) } }
        .sheet(isPresented: $store.confirmUpdates) { UpdateConfirmation().environmentObject(store) }
        .sheet(isPresented: $store.confirmCleanup) { CleanupConfirmation().environmentObject(store) }
        .alert("Upmantle", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) { Button(L10n.text("OK")) { store.error = nil } } message: { Text(L10n.display(store.error ?? "")) }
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
        if store.busy { return L10n.text("Une opération est en cours.") }
        if store.lastScan == nil { return L10n.text("Un Mac à jour, l’esprit tranquille.") }
        if store.lastScanFailures > 0 { return L10n.text("Votre recherche mérite un coup d’œil.") }
        return store.updatesCount == 0 ? L10n.text("Aucune mise à jour détectée.") : (store.updatesCount == 1 ? L10n.text("Une mise à jour disponible.") : L10n.text("%@ mises à jour disponibles.", String(store.updatesCount)))
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PageIntro(title: L10n.text("Bonjour !"), subtitle: L10n.text("Prenez soin de votre Mac, simplement."))
                VStack(alignment: .leading, spacing: 18) {
                    FeatureIcon(symbol: "arrow.down.circle", size: 42)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(updateTitle).font(.system(size: 25, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                        Text(store.lastScanFailures > 0 ? L10n.text("Certaines sources n’ont pas pu être vérifiées. Retrouvez les détails dans les mises à jour.") : L10n.text("Vos applications et vos outils, réunis au même endroit."))
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        Button { Task { await store.scan() } } label: {
                            Label(store.lastScan == nil ? L10n.text("Vérifier les mises à jour") : L10n.text("Vérifier à nouveau"), systemImage: "arrow.clockwise")
                        }.primaryAction().controlSize(.large).disabled(store.busy)
                        if !store.updatable.isEmpty {
                            Button(L10n.text("Tout mettre à jour…")) { store.prepareUpdates(all: true) }
                                .secondaryAction().disabled(store.busy)
                        }
                        if store.lastScan != nil {
                            Button(L10n.text("Voir les résultats")) { navigate(.updates) }.buttonStyle(.link)
                        }
                    }
                    if let date = store.lastScan {
                        Text(L10n.text("Dernière vérification : %@", String(describing: L10n.date(date))))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(24).softCard()
                HStack(alignment: .top, spacing: 16) {
                    QuickAccessCard(title: L10n.text("Un peu d’espace en plus"), subtitle: L10n.text("Faites le ménage dans les caches, en toute simplicité."), detail: L10n.text("%@ disponibles", String(describing: bytes(store.diskFree))), symbol: "sparkles", actionTitle: L10n.text("Préparer un nettoyage")) { navigate(.cleanup) }
                    QuickAccessCard(title: L10n.text("Votre sélection de logiciels"), subtitle: L10n.text("Retrouvez les applications et outils de votre Brewfile."), detail: store.brewURL == nil ? L10n.text("Aucun Brewfile détecté") : L10n.text("%@ logiciels déclarés", String(describing: BrewfileReader.entries(store.brewText).count)), symbol: "doc.text", actionTitle: L10n.text("Consulter le Brewfile")) { navigate(.brewfile) }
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
                        Text(L10n.text("Sources de mises à jour")).font(.callout.weight(.medium))
                        Spacer()
                        Text(L10n.text("%@ détectées", String(describing: detected))).font(.caption).foregroundStyle(.secondary)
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
            if count > 0 { return count == 1 ? "Détecté · 1 mise à jour" : "Détecté · \(count) mises à jour" }
            let maintenance = store.items.filter { $0.manager == state.manager && $0.maintenance }.count
            if maintenance > 0 { return maintenance == 1 ? "1 opération disponible" : "\(maintenance) opérations disponibles" }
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
                    Text(L10n.display(summary)).font(.caption).foregroundStyle(color).lineLimit(1)
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                }.padding(.horizontal, 8).padding(.vertical, 11).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(L10n.text("%@, %@, détails", String(describing: state.manager.title), String(describing: summary)))
            if expanded {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.display(state.detail)).font(.caption).foregroundStyle(.secondary)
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
            PageIntro(title: L10n.text("Mises à jour"), subtitle: L10n.text("Recherchez et installez les dernières versions de vos applications et outils."))
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(L10n.text("Rechercher un logiciel…"), text: $query).textFieldStyle(.plain)
            }.frame(height: 18).padding(10).softCard().disabled(store.busy)
            HStack(spacing: 10) {
                if store.items.isEmpty {
                    Button(L10n.text("Rechercher les mises à jour")) { Task { await store.scan() } }.primaryAction().disabled(store.busy)
                } else {
                    Button(L10n.text("Rechercher à nouveau")) { Task { await store.scan() } }.secondaryAction().disabled(store.busy)
                }
                Button(L10n.text("Actualiser les sources")) { Task { await store.refreshMetadata() } }.secondaryAction().disabled(store.busy || store.environment.resolve("brew") == nil)
                Spacer(minLength: 0)
                Menu {
                    Button(L10n.text("Sélectionner les mises à jour")) { store.selected = Set(store.updatable.map(\.id)) }
                    Button(L10n.text("Tout désélectionner")) { store.selected = [] }
                } label: { Label(L10n.text("Sélection"), systemImage: "checklist") }.fixedSize().disabled(store.busy)
            }
            HStack {
                Picker(L10n.text("Afficher"), selection: $category) { ForEach(UpdateCategory.allCases) { Text(L10n.text($0.rawValue)).tag($0) } }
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
                    candidateSection(L10n.text("Mises à jour disponibles"), items: filtered.filter { !$0.maintenance && !$0.isAppleUpdate })
                    candidateSection(L10n.text("Mises à jour Apple · macOS et Xcode"), items: filtered.filter { $0.isAppleUpdate })
                    candidateSection(L10n.text("Extensions et plugins"), items: filtered.filter { $0.manager == .vscode || $0.manager == .intellij })
                    candidateSection(L10n.text("Autres actualisations"), items: filtered.filter { $0.maintenance && $0.manager != .vscode && $0.manager != .intellij })
                }.listStyle(.inset).scrollContentBackground(.hidden).frame(minHeight: 80, maxHeight: .infinity).softCard()
            }
            HStack {
                if !store.items.isEmpty {
                    Button(L10n.text("Installer la sélection…")) { store.prepareUpdates() }.primaryAction().disabled(!canInstall)
                    Text(L10n.text("%@ sélectionnée(s)", String(describing: store.selected.count))).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(L10n.text("Réglages macOS"), systemImage: "arrow.up.right") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!) }.secondaryAction()
            }
            DisclosureGroup(L10n.text("À propos de la recherche")) {
                Text(L10n.text("Actualisez les sources Homebrew pour obtenir leurs dernières informations. Les actions sans comparaison de version restent identifiées dans les détails.")).font(.caption).foregroundStyle(.secondary)
            }.font(.caption)
        }.padding(AppDesign.pageInset).frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
        }
    }
    private var emptyTitle: String {
        if !query.isEmpty { return L10n.text("Aucun logiciel trouvé") }
        if !store.items.isEmpty { return L10n.text("Aucun élément dans cette catégorie") }
        if store.busy { return L10n.text("Recherche en cours…") }
        if store.lastScan != nil && store.lastScanFailures > 0 { return L10n.text("Recherche incomplète") }
        return store.lastScan == nil ? L10n.text("Recherchons vos mises à jour") : L10n.text("Aucune mise à jour disponible")
    }
    private var emptyDescription: String {
        if !query.isEmpty { return L10n.text("Essayez un autre nom ou une autre source.") }
        if !store.items.isEmpty { return L10n.text("Choisissez Tout pour retrouver l’ensemble des résultats.") }
        if store.busy { return L10n.text("Les résultats apparaîtront au fil de la recherche.") }
        if store.lastScan != nil && store.lastScanFailures > 0 { return L10n.text("Certaines sources n’ont pas pu être vérifiées. Consultez le journal et relancez la recherche.") }
        return store.lastScan == nil ? L10n.text("Lancez une recherche pour vérifier les dernières versions de vos logiciels.") : L10n.text("La recherche est terminée. Consultez le tableau de bord pour vérifier l’état de chaque source.")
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
            Toggle(L10n.text("Sélectionner %@", item.name), isOn: Binding(get: { store.selected.contains(item.id) }, set: { if $0 { store.selected.insert(item.id) } else { store.selected.remove(item.id) } })).labelsHidden().toggleStyle(.checkbox).disabled(store.busy || blocked != nil)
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
                    else if blocked != nil { StatusBadge(title: L10n.text("À autoriser"), status: .warning) }
                }
                if !item.current.isEmpty || !item.latest.isEmpty { Text(item.current + (item.latest.isEmpty ? "" : " → " + item.latest)).font(.caption).foregroundStyle(.secondary) }
                DisclosureGroup(L10n.text("Détails")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(item.manager.title) · \(item.kind)")
                        if let blocked { Label(L10n.display(blocked), systemImage: "lock") }
                        if !item.note.isEmpty { Text(L10n.display(item.note)) }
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
                PageIntro(title: L10n.text("Nettoyage"), subtitle: L10n.text("Supprimez les caches devenus inutiles, à votre rythme."))
                HStack {
                    StatCard(title: L10n.text("Disponible"), value: bytes(store.diskFree), icon: "internaldrive")
                    StatCard(title: L10n.text("Variation du dernier nettoyage"), value: bytes(store.recovered), icon: "arrow.up.right")
                }
                Picker(L10n.text("Mode"), selection: $store.cleanupDeep) { Text(L10n.text("Standard")).tag(false); Text(L10n.text("Approfondi")).tag(true) }.pickerStyle(.segmented)
                DisclosureGroup(L10n.text("Caches concernés et détails")) {
                GroupBox(store.cleanupDeep ? L10n.text("Nettoyage approfondi") : L10n.text("Nettoyage standard")) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(store.cleanupDeep ? L10n.text("Tous les téléchargements Homebrew en cache") : L10n.text("Téléchargements Homebrew en cache de plus de 7 jours"), systemImage: "shippingbox")
                        ForEach(store.cleanupPlan) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                Label(L10n.display(item.name), systemImage: "checkmark.circle").font(.callout)
                                DisclosureGroup(L10n.text("Détails")) { Text(item.command?.display ?? "").font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary).textSelection(.enabled) }.font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                }
                }.font(.callout).padding(16).softCard()
                DisclosureGroup(L10n.text("Que va-t-il se passer ?")) {
                Text(store.cleanupDeep ? L10n.text("Le mode approfondi supprime aussi les caches de modules et de fuzzing Go et vide les caches NPM et uv. Des téléchargements et compilations seront nécessaires lors des prochains usages.") : L10n.text("Le mode standard vérifie le cache NPM, vide les caches de compilation et de tests Go, purge pip et élague uv. uv peut retirer ses environnements de projet centralisés, qu’il recréera à la demande."))
                    .foregroundStyle(.secondary)
                }.font(.callout)
                Label(L10n.text("Vos fichiers personnels, machines virtuelles et modèles restent en place."), systemImage: "lock.shield").font(.callout)
                Button(L10n.text("Prévisualiser le nettoyage…")) { store.previewCleanup() }.primaryAction()
                Text(L10n.text("La variation d’espace est mesurée sur le volume ; elle peut inclure l’activité d’autres applications et être négative.")).font(.caption).foregroundStyle(.secondary)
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
                PageIntro(title: L10n.text("Votre Brewfile"), subtitle: L10n.text("Votre sélection d’applications et d’outils, au même endroit."))
                HStack(spacing: 14) {
                    FeatureIcon(symbol: "doc.text", size: 42)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(store.brewURL == nil ? L10n.text("Aucun Brewfile détecté") : L10n.text("%@ logiciels déclarés", String(describing: entries.count))).font(.headline)
                        Text(L10n.text("Votre fichier reste sous votre contrôle.")).font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(L10n.text("Ouvrir le fichier")) { if let url = store.brewURL { NSWorkspace.shared.open(url) } }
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
                DisclosureGroup(L10n.text("Fichier et informations techniques")) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(store.brewURL?.path ?? L10n.text("Brewfile global introuvable")).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                        Text(store.brewText.isEmpty ? L10n.text("Aucun contenu à afficher.") : store.brewText).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                        Text(L10n.text("Lecture seule. Le Ruby du Brewfile et ses hooks ne sont jamais exécutés. Les déclarations Go alimentent les actions de maintenance ; les autres paquets sont détectés via leurs gestionnaires.")).font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
                }.padding(16).softCard()
                Button(L10n.text("Relire le Brewfile"), systemImage: "arrow.clockwise") { store.detect() }.secondaryAction().disabled(store.busy)
            }.padding(AppDesign.pageInset)
        }
    }
}
struct HistoryView: View {
    @EnvironmentObject var store: AppStore
    @ViewState<String> private var query = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageIntro(title: L10n.text("Historique"), subtitle: L10n.text("Gardez une trace de vos mises à jour et nettoyages."))
            HStack { TextField(L10n.text("Filtrer l’historique"), text: $query).textFieldStyle(.roundedBorder); Button(L10n.text("Ouvrir les journaux")) { NSWorkspace.shared.open(store.logs) } }
            List(store.history.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }) { record in
                HStack(alignment: .top) {
                    Image(systemName: record.status == 0 ? "checkmark.circle.fill" : record.status == 125 ? "exclamationmark.triangle.fill" : "xmark.octagon.fill")
                        .foregroundStyle(record.status == 0 ? AppDesign.success : record.status == 125 ? AppDesign.warning : AppDesign.error).frame(width: 24)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(L10n.display(record.title)).font(.headline)
                        Text(L10n.text("%@ · %@ s", String(describing: L10n.date(record.date)), String(describing: Int(record.duration)))).font(.caption).foregroundStyle(.secondary)
                        DisclosureGroup(L10n.text("Détails de l’opération")) {
                            Text(record.command).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                            Text(L10n.text("Code de sortie : %@", String(describing: record.status))).font(.caption).foregroundStyle(.secondary)
                        }.font(.caption).foregroundStyle(.secondary)
                        if let delta = record.diskDelta { Text(L10n.text("Variation d’espace : %@", String(describing: bytes(delta)))).font(.caption) }
                    }
                    Spacer()
                    Button(L10n.text("Journal")) { NSWorkspace.shared.open(URL(fileURLWithPath: record.logFile)) }
                }.padding(.vertical, 5)
            }.listStyle(.inset).scrollContentBackground(.hidden).softCard().overlay { if store.history.isEmpty { ContentUnavailableView(L10n.text("Aucune opération"), systemImage: "clock") } }
        }.padding(AppDesign.pageInset)
    }
}
struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageIntro(title: L10n.text("Paramètres"), subtitle: L10n.text("Personnalisez Upmantle, ses autorisations et la protection de votre Mac."))
                .padding(.horizontal, AppDesign.pageInset).padding(.top, AppDesign.pageInset)
            Form {
                Section {
                    Picker(L10n.text("Langue"), selection: $store.languagePreference) {
                        Text(L10n.text("Système (automatique)")).tag("system")
                        Text(L10n.text("Français")).tag("fr")
                        Text(L10n.text("English")).tag("en")
                    }
                    Picker(L10n.text("Apparence"), selection: $store.appearance) { Text(L10n.text("Système (automatique)")).tag("system"); Text(L10n.text("Clair")).tag("light"); Text(L10n.text("Sombre")).tag("dark") }
                    Text(L10n.text("Le mode Système suit les changements d’apparence de macOS, sans redémarrage.")).font(.caption).foregroundStyle(.secondary)
                    Text(L10n.text("Fermer la fenêtre laisse Upmantle accessible dans la barre des menus. Les installations restent toujours à votre initiative.")).font(.caption).foregroundStyle(.secondary)
                } header: { SettingsHeading(title: L10n.text("Application"), symbol: "macwindow") }
                Section {
                    LoginItemSettingsView(controller: store.systemPreferences)
                } header: { SettingsHeading(title: L10n.text("Ouverture de session"), symbol: "power") }
                Section {
                    NotificationSettingsView(controller: store.systemPreferences)
                } header: { SettingsHeading(title: L10n.text("Notifications macOS"), symbol: "bell.badge") }
                Section {
                    ScheduleSettingsView()
                } header: { SettingsHeading(title: L10n.text("Recherches automatiques"), symbol: "calendar.badge.clock") }
                Section {
                    Toggle(L10n.text("Autoriser les demandes de droits administrateur"), isOn: $store.allowSudo)
                    Text(L10n.text("Les installations Homebrew, App Store et Apple pourront demander une authentification lorsque nécessaire. Les mises à jour macOS nécessitent le mot de passe du propriétaire du volume. Touch ID est proposé par macOS s’il est configuré pour sudo ; sinon une fenêtre permet de saisir le mot de passe. Les exclusions restent actives.")).font(.caption).foregroundStyle(.secondary)
                } header: { SettingsHeading(title: L10n.text("Autorisations administrateur"), symbol: "lock") }
                Section {
                    Text(L10n.text("Les composants de sécurité et VPN connus sont toujours bloqués. Ajoutez les noms des autres logiciels gérés par votre entreprise ci-dessous, un motif par ligne. Les applications graphiques (dont Sparkle) restent bloquées tant que leur identifiant exact n’est pas autorisé.")).font(.callout)
                    Text(L10n.text("Exclusions supplémentaires")).font(.headline)
                    TextEditor(text: $store.exclusionsText).font(.system(.callout, design: .monospaced)).frame(height: 70).padding(6).background(AppDesign.surface, in: RoundedRectangle(cornerRadius: 6)).overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(AppDesign.separator, lineWidth: 0.5) }
                    Text(L10n.text("Applications vérifiées comme non gérées (identifiants exacts, un par ligne)")).font(.headline)
                    TextEditor(text: $store.approvedText).font(.system(.callout, design: .monospaced)).frame(height: 70).padding(6).background(AppDesign.surface, in: RoundedRectangle(cornerRadius: 6)).overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(AppDesign.separator, lineWidth: 0.5) }
                    Text(L10n.text("Exemple : brew:cask:rectangle. Pour mas et Sparkle, copiez l’identifiant affiché dans Mises à jour. Une autorisation ne contourne jamais les exclusions sensibles, les contrôles de dépendances et les restrictions d’installateur.")).font(.caption).foregroundStyle(.secondary)
                } header: { SettingsHeading(title: L10n.text("Protection de votre Mac"), symbol: "shield.lefthalf.filled") }
                Section {
                    DisclosureGroup(L10n.text("Options avancées · outils et environnement")) {
                        TextField(L10n.text("Dossiers PATH supplémentaires (séparés par :)"), text: $store.additionalPATH)
                        Text(L10n.text("Chemins absolus uniquement. Les dossiers courants de Homebrew, NPM, Go, Rust et ~/.local/bin sont détectés sans charger .zshrc.")).font(.caption).foregroundStyle(.secondary)
                        Button(L10n.text("Redétecter les outils")) { store.detect() }
                        LabeledContent(L10n.text("Brewfile"), value: store.brewURL?.path ?? L10n.text("Absent"))
                        DisclosureGroup(L10n.text("PATH effectif")) { Text(store.environment.values["PATH"] ?? "").font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
                    }
                } header: { SettingsHeading(title: L10n.text("Environnement"), symbol: "laptopcomputer") }
            }.formStyle(.grouped).scrollContentBackground(.hidden).disabled(store.busy)
                .task { await store.systemPreferences.refresh() }
        }
    }
}
struct UpdateConfirmation: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L10n.text("Confirmer %@ opération(s)", String(describing: store.pending.count))).font(.title2.bold())
            Text(L10n.text("Les logiciels sélectionnés seront modifiés. Les contrôles de sécurité seront répétés avant chaque commande ; un échec n’arrêtera pas la suite."))
            if store.pending.contains(where: { $0.manager == .macOS }) {
                Label(L10n.text("Les mises à jour Apple sont installées après les autres logiciels. Un mot de passe propriétaire peut être requis."), systemImage: "apple.logo").font(.callout)
                Toggle(L10n.text("Autoriser l’authentification nécessaire aux mises à jour Apple"), isOn: $store.allowSudo)
                HStack {
                    Toggle(L10n.text("J’accepte les conditions de licence Apple pour ces mises à jour"), isOn: $store.agreeToAppleLicense)
                    Link(L10n.text("Lire"), destination: URL(string: "https://www.apple.com/legal/sla/")!)
                }
                Toggle(L10n.text("Autoriser le redémarrage automatique du Mac si nécessaire"), isOn: $store.restartAfterUpdates)
                Text(L10n.text("En activant cette option, vous autorisez Apple à fermer les applications et redémarrer. Enregistrez vos documents avant de confirmer.")).font(.caption).foregroundStyle(.secondary)
            }
            if store.allowSudo { Label(L10n.text("Des droits administrateur pourront être demandés pour les applications sélectionnées."), systemImage: "lock.shield").font(.callout) }
            ScrollView { VStack(alignment: .leading, spacing: 12) { ForEach(store.pending) { item in
                VStack(alignment: .leading) { Text(item.name).font(.headline); Text(item.command?.display ?? "").font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
            } } }.frame(maxHeight: 300)
            HStack { Spacer(); Button(L10n.text("Annuler"), role: .cancel) { store.confirmUpdates = false }; Button(L10n.text("Exécuter")) { store.confirmUpdates = false; Task { await store.executePending() } }.primaryAction() }
        }.padding(AppDesign.pageInset).frame(width: 620)
    }
}
struct CleanupConfirmation: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L10n.text("Confirmer le nettoyage")).font(.title2.bold())
            Text(L10n.text("Les caches supprimés ne passent pas par la Corbeille. Des téléchargements ou compilations pourront être nécessaires ensuite."))
            Text(L10n.text("Homebrew : %@ fichier(s), %@", String(describing: store.cacheFiles.count), String(describing: bytes(store.cacheFiles.reduce(0) { $0 + $1.size })))).font(.headline)
            ScrollView { VStack(alignment: .leading, spacing: 8) {
                ForEach(store.cacheFiles, id: \.url) { file in Text(file.url.path).font(.system(.caption, design: .monospaced)) }
                ForEach(store.cleanupPlan) { item in Text(item.command?.display ?? "").font(.system(.caption, design: .monospaced)) }
            }.frame(maxWidth: .infinity, alignment: .leading) }.frame(maxHeight: 300)
            Text(L10n.text("La taille des caches gérés par commande n’est pas estimée. Seuls les fichiers Homebrew listés et les commandes affichées seront traités.")).font(.caption).foregroundStyle(.secondary)
            HStack { Spacer(); Button(L10n.text("Annuler"), role: .cancel) { store.confirmCleanup = false }; Button(L10n.text("Supprimer les caches"), role: .destructive) { store.confirmCleanup = false; Task { await store.clean() } }.primaryAction() }
        }.padding(AppDesign.pageInset).frame(width: 640)
    }
}

private extension Candidate {
    var isAppleUpdate: Bool { manager == .macOS || (manager == .mas && kind == "497799835") }
}
