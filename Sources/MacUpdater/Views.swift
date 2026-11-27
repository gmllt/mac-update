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
                    BrandMark()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mac Updater").font(.headline)
                        Text("Un Mac à jour, simplement.").font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 20)
                List(Page.allCases, selection: $page) { item in
                    Label { Text(item.rawValue) } icon: { Image(systemName: item.icon).foregroundStyle(page == item ? AppDesign.accent : Color.secondary) }
                        .padding(.vertical, 4).tag(item)
                }.listStyle(.sidebar)
            }.navigationSplitViewColumnWidth(min: 205, ideal: 220)
            VStack(alignment: .leading, spacing: 4) {
                Label("Sur votre Mac", systemImage: "lock.shield")
                Text("Vos données restent ici").font(.caption).foregroundStyle(.secondary)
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
                RunPanel(showLogs: $showLogs)
                    .floatingGlass()
                    .padding(.horizontal, 20).padding(.bottom, 16).padding(.top, 8)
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
        .alert("Mac Updater", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) { Button("OK") { store.error = nil } } message: { Text(store.error ?? "") }
    }
}
struct StatCard: View {
    let title: String, value: String, icon: String
    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium)).foregroundStyle(AppDesign.accent)
                    .frame(width: 34, height: 34).background(AppDesign.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 9))
                Text(value).font(.system(size: 25, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                Text(title).font(.callout).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
struct DashboardView: View {
    @EnvironmentObject var store: AppStore
    var navigate: (Page) -> Void = { _ in }
    @ViewState<Bool> private var showTools = false
    private var detected: Int { store.managers.filter { $0.path != nil }.count }
    private var headline: String {
        if store.busy { return "On s’en occupe." }
        if store.lastScan == nil { return "Prenez soin de votre Mac." }
        return store.updatesCount == 0 ? "Tout est à jour." : "Du nouveau pour votre Mac."
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("VOTRE MAC", systemImage: "laptopcomputer").font(.system(size: 10, weight: .semibold)).tracking(1.8).foregroundStyle(.secondary)
                        Text(headline).font(.system(size: 32, weight: .semibold, design: .rounded)).fixedSize(horizontal: false, vertical: true)
                        Text(store.lastScan == nil ? "Les dernières versions de vos logiciels, et un peu plus de place pour l’essentiel." : "Retrouvez vos mises à jour et gardez de l’espace libre, en quelques gestes.")
                            .font(.callout).foregroundStyle(.secondary).lineSpacing(4)
                        Button { Task { await store.scan() } } label: {
                            Label(store.busy ? "Recherche en cours…" : "Rechercher les mises à jour", systemImage: "arrow.clockwise")
                                .padding(.horizontal, 8).padding(.vertical, 5)
                        }.primaryAction().controlSize(.large).disabled(store.busy).padding(.top, 8)
                        if let date = store.lastScan {
                            Text("Dernière recherche : \(date.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    MacStatusArtwork(busy: store.busy, checked: store.lastScan != nil && store.updatesCount == 0)
                }.padding(28).frame(maxWidth: .infinity, alignment: .leading).softCard()
                HStack(alignment: .top, spacing: 16) {
                    overviewCard(title: "Vos mises à jour", value: store.lastScan == nil ? "À découvrir" : "\(store.updatesCount) disponible\(store.updatesCount > 1 ? "s" : "")", subtitle: "Choisissez ce que vous souhaitez installer.", symbol: "arrow.down.app", page: .updates)
                    overviewCard(title: "Un peu d’espace", value: bytes(store.diskFree), subtitle: "Disponibles pour ce qui compte.", symbol: "internaldrive", page: .cleanup)
                }
                HStack {
                    Text("Tout est à portée de main").font(.headline)
                    Spacer()
                    Button("Tout mettre à jour…") { store.prepareUpdates(all: true) }.disabled(store.busy || store.updatable.isEmpty).secondaryAction()
                }
                DisclosureGroup(isExpanded: $showTools) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 12) {
                        ForEach(store.managers) { state in
                            HStack(spacing: 10) {
                                Image(systemName: "shippingbox").foregroundStyle(state.path == nil ? Color.secondary : AppDesign.accent)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(state.manager.title).font(.callout.weight(.medium))
                                    Text(state.detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: state.path == nil ? "minus.circle" : "checkmark.circle.fill").foregroundStyle(state.path == nil ? Color.secondary : AppDesign.success)
                            }.padding(10).help(state.path ?? "Configurer les outils dans Paramètres")
                        }
                    }.padding(.top, 12)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "square.stack.3d.up").foregroundStyle(AppDesign.accent).font(.title3)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Vos sources de mises à jour").font(.callout.weight(.medium))
                            Text("\(detected) source\(detected > 1 ? "s" : "") connectée\(detected > 1 ? "s" : "") · Tout fonctionne sur votre Mac").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }.padding(18).softCard()
                Label("Vous gardez le contrôle : chaque installation et chaque nettoyage sont confirmés avant de commencer.", systemImage: "hand.raised")
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
            }.padding(28).frame(maxWidth: 1050).frame(maxWidth: .infinity)
        }
    }
    private func overviewCard(title: String, value: String, subtitle: String, symbol: String, page: Page) -> some View {
        Button { navigate(page) } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Image(systemName: symbol).font(.title2).foregroundStyle(AppDesign.accent)
                    Spacer()
                    Image(systemName: "arrow.up.right").font(.caption.weight(.medium)).foregroundStyle(.tertiary)
                }
                Text(value).font(.system(size: 24, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.callout.weight(.medium))
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(22).softCard()
                .contentShape(RoundedRectangle(cornerRadius: AppDesign.radius))
        }.buttonStyle(.plain).accessibilityLabel("\(title), \(value)")
    }
}
struct UpdatesView: View {
    @EnvironmentObject var store: AppStore
    @ViewState<String> private var query = ""
    var filtered: [Candidate] { store.items.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.manager.title.localizedCaseInsensitiveContains(query) } }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageIntro(title: "Un nouveau départ, à chaque version.", subtitle: "Retrouvez les nouveautés de vos logiciels et choisissez vos mises à jour.")
            HStack {
                TextField("Rechercher un logiciel", text: $query).textFieldStyle(.roundedBorder)
                Button("Sélectionner les mises à jour") { store.selected = Set(store.updatable.map(\.id)) }
                Button("Aucune") { store.selected = [] }
            }.disabled(store.busy)
            HStack {
                Button("Mettre à jour la sélection…") { store.prepareUpdates() }.primaryAction().disabled(store.busy || !store.items.contains(where: { store.selected.contains($0.id) && store.policy.reason($0) == nil }))
                Button("Actualiser les sources") { Task { await store.refreshMetadata() } }.disabled(store.busy || store.environment.resolve("brew") == nil)
                Spacer()
                Button("macOS ↗") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!) }
            }
            if store.items.isEmpty {
                ContentUnavailableView("Aucun résultat", systemImage: "shippingbox", description: Text("Recherchez les dernières versions pour retrouver vos mises à jour ici."))
            } else {
                List {
                    Section("Mises à jour détectées") { ForEach(filtered.filter { !$0.maintenance }) { CandidateRow(item: $0) } }
                    Section("Autres actualisations") { ForEach(filtered.filter(\.maintenance)) { CandidateRow(item: $0) } }
                }.listStyle(.inset).scrollContentBackground(.hidden).softCard()
            }
            DisclosureGroup("À propos de la recherche") { Text("Homebrew utilise les informations locales. Actualisez les sources pour obtenir les dernières versions. Certaines actualisations ne permettent pas de comparer les versions à l’avance. Les installations peuvent exécuter les scripts des éditeurs.").font(.caption).foregroundStyle(.secondary) }.font(.caption)
        }.padding(20)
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
                .frame(width: 34, height: 34).background(AppDesign.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(item.name).font(.headline)
                    Text(item.manager.title).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    let status = store.statuses[item.id]
                    StatusBadge(title: status ?? (blocked != nil ? "À autoriser" : "En attente"), status: status.map(VisualStatus.init) ?? (blocked != nil ? .warning : .waiting))
                }
                if !item.current.isEmpty || !item.latest.isEmpty { Text(item.current + (item.latest.isEmpty ? "" : " → " + item.latest)).font(.caption).foregroundStyle(.secondary) }
                if let blocked { Label(blocked, systemImage: "lock").font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
                else if !item.note.isEmpty { Text(item.note).font(.caption).foregroundStyle(.secondary) }
                DisclosureGroup("Détails") { Text("\(item.manager.title) · \(item.kind)").font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }.font(.caption).foregroundStyle(.secondary)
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
                PageIntro(title: "Faites de la place à l’essentiel.", subtitle: "Supprimez les caches devenus inutiles, à votre rythme.")
                HStack {
                    StatCard(title: "Disponible", value: bytes(store.diskFree), icon: "internaldrive")
                    StatCard(title: "Variation du dernier nettoyage", value: bytes(store.recovered), icon: "arrow.up.right")
                }
                Picker("Mode", selection: $store.cleanupDeep) { Text("Standard").tag(false); Text("Approfondi").tag(true) }.pickerStyle(.segmented)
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
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageIntro(title: "Vos logiciels, en un endroit.", subtitle: "Consultez la liste définie dans votre Brewfile.")
            Text(store.brewURL?.path ?? "Brewfile global introuvable").font(.system(.callout, design: .monospaced)).textSelection(.enabled)
            HStack {
                Button("Relire") { store.detect() }.disabled(store.busy)
                Button("Ouvrir dans l’éditeur") { if let url = store.brewURL { NSWorkspace.shared.open(url) } }.disabled(store.brewURL == nil)
                Spacer()
                Text("\(BrewfileReader.entries(store.brewText).count) logiciels déclarés").foregroundStyle(.secondary)
            }
            ScrollView { Text(store.brewText.isEmpty ? "Aucun contenu à afficher." : store.brewText).font(.system(.callout, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding() }.background(AppDesign.surface, in: RoundedRectangle(cornerRadius: AppDesign.radius)).overlay { RoundedRectangle(cornerRadius: AppDesign.radius).strokeBorder(AppDesign.separator.opacity(0.45), lineWidth: 0.5) }
            Label("Lecture seule. Le Ruby du Brewfile et ses hooks ne sont jamais exécutés. Les déclarations Go alimentent les actions de maintenance ; les autres paquets sont détectés via leurs gestionnaires.", systemImage: "lock.doc").font(.caption).foregroundStyle(.secondary)
        }.padding(20)
    }
}
struct HistoryView: View {
    @EnvironmentObject var store: AppStore
    @ViewState<String> private var query = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageIntro(title: "Tout ce qui a changé.", subtitle: "Gardez une trace de vos mises à jour et nettoyages.")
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
        }.padding(20)
    }
}
struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        Form {
            Section {
                DisclosureGroup("Options avancées · outils et environnement") {
                    TextField("Dossiers PATH supplémentaires (séparés par :)", text: $store.additionalPATH)
                    Text("Chemins absolus uniquement. Les dossiers courants de Homebrew, NPM, Go, Rust et ~/.local/bin sont détectés sans charger .zshrc.").font(.caption).foregroundStyle(.secondary)
                    Button("Redétecter les outils") { store.detect() }
                    LabeledContent("Brewfile", value: store.brewURL?.path ?? "Absent")
                    DisclosureGroup("PATH effectif") { Text(store.environment.values["PATH"] ?? "").font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
                }
            }
            Section("Autorisations administrateur") {
                Toggle("Autoriser les demandes sudo pour les applications sélectionnées", isOn: $store.allowSudo)
                Text("Homebrew et le Mac App Store pourront demander une authentification lorsque nécessaire. Touch ID est proposé par macOS s’il est configuré pour sudo ; sinon une fenêtre permet de saisir le mot de passe. Les exclusions restent actives.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Protection du Mac professionnel") {
                Text("Les composants de sécurité et VPN connus sont toujours bloqués. Ajoutez les noms des autres logiciels gérés par votre entreprise ci-dessous, un motif par ligne. Les applications graphiques (dont Sparkle) restent bloquées tant que leur identifiant exact n’est pas autorisé.").font(.callout)
                Text("Exclusions supplémentaires").font(.headline)
                TextEditor(text: $store.exclusionsText).font(.system(.callout, design: .monospaced)).frame(height: 70).padding(6).background(AppDesign.surface, in: RoundedRectangle(cornerRadius: 6)).overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(AppDesign.separator, lineWidth: 0.5) }
                Text("Applications vérifiées comme non gérées (identifiants exacts, un par ligne)").font(.headline)
                TextEditor(text: $store.approvedText).font(.system(.callout, design: .monospaced)).frame(height: 70).padding(6).background(AppDesign.surface, in: RoundedRectangle(cornerRadius: 6)).overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(AppDesign.separator, lineWidth: 0.5) }
                Text("Exemple : brew:cask:rectangle. Pour mas et Sparkle, copiez l’identifiant affiché dans Mises à jour. Une autorisation ne contourne jamais les exclusions sensibles, les contrôles de dépendances et les restrictions d’installateur.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Application") {
                Picker("Apparence", selection: $store.appearance) { Text("Système (automatique)").tag("system"); Text("Clair").tag("light"); Text("Sombre").tag("dark") }
                Text("Le mode Système suit les changements d’apparence de macOS, sans redémarrage.").font(.caption).foregroundStyle(.secondary)
                Toggle("Notifications de fin d’opération", isOn: Binding(get: { store.notifications }, set: { store.enableNotifications($0) }))
                Text("Fermer la fenêtre laisse l’application accessible dans la barre des menus. Les recherches et mises à jour sont déclenchées manuellement.").font(.caption).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped).disabled(store.busy)
    }
}
struct UpdateConfirmation: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Confirmer \(store.pending.count) opération(s)").font(.title2.bold())
            Text("Les logiciels sélectionnés seront modifiés. Les contrôles de sécurité seront répétés avant chaque commande ; un échec n’arrêtera pas la suite.")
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
