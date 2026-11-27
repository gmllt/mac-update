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
    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: $page) { item in Label(item.rawValue, systemImage: item.icon).tag(item) }
                .navigationTitle("Mac Updater").navigationSplitViewColumnWidth(min: 180, ideal: 205)
            VStack(alignment: .leading, spacing: 4) {
                Label("Exécution locale", systemImage: "lock.shield")
                Text("Sans privilèges administrateur").font(.caption).foregroundStyle(.secondary)
            }.font(.caption).padding()
        } detail: {
            VStack(spacing: 0) {
                Group {
                    switch page ?? .dashboard {
                    case .dashboard: DashboardView()
                    case .updates: UpdatesView()
                    case .cleanup: CleanupView()
                    case .brewfile: BrewfileView()
                    case .history: HistoryView()
                    case .settings: SettingsView()
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        if store.busy { ProgressView().controlSize(.small) }
                        Text(store.current).font(.callout).lineLimit(1).help(store.current)
                        Spacer()
                        if store.busy { Text("\(store.completed)/\(store.total)").monospacedDigit().foregroundStyle(.secondary)
                            Button(store.stopRequested ? "Arrêt demandé" : "Arrêter après l’opération") { store.stopRequested = true }.disabled(store.stopRequested)
                        }
                        Button { showLogs.toggle() } label: { Image(systemName: "terminal") }.help("Afficher le journal")
                    }
                    if store.busy { ProgressView(value: store.progress) }
                    if showLogs {
                        ScrollViewReader { proxy in
                            ScrollView {
                                Text(store.log.isEmpty ? "Aucune opération dans cette session." : store.log).font(.system(.caption, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                                Color.clear.frame(height: 1).id("end")
                            }.frame(height: 170).onChange(of: store.log) { _, _ in proxy.scrollTo("end") }
                        }
                        HStack {
                            Text("Affichage limité ; journal complet sur disque.").font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Button("Ouvrir les journaux") { NSWorkspace.shared.open(store.logs) }
                        }
                    }
                }.padding(12).background(.bar)
            }
            .navigationTitle((page ?? .dashboard).rawValue)
            .toolbar {
                ToolbarItem {
                    Button { Task { await store.scan() } } label: { Label("Rechercher", systemImage: "arrow.clockwise") }.disabled(store.busy)
                }
            }
        }
        .frame(minWidth: 880, minHeight: 620)
        .sheet(isPresented: $store.confirmUpdates) { UpdateConfirmation().environmentObject(store) }
        .sheet(isPresented: $store.confirmCleanup) { CleanupConfirmation().environmentObject(store) }
        .alert("Mac Updater", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) { Button("OK") { store.error = nil } } message: { Text(store.error ?? "") }
    }
}
struct StatCard: View {
    let title: String, value: String, icon: String
    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                Label(title, systemImage: icon).font(.callout).foregroundStyle(.secondary)
                Text(value).font(.system(size: 27, weight: .semibold, design: .rounded)).monospacedDigit()
            }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
        }
    }
}
struct DashboardView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Votre Mac, à jour.").font(.largeTitle.bold())
                    Text("Logiciels, outils de développement et caches, au même endroit.").foregroundStyle(.secondary)
                }
                HStack {
                    StatCard(title: "Mises à jour détectées", value: store.lastScan == nil ? "À rechercher" : "\(store.updatesCount)", icon: "arrow.down.circle")
                    StatCard(title: "Espace disponible", value: bytes(store.diskFree), icon: "internaldrive")
                    StatCard(title: "Gestionnaires", value: "\(store.managers.filter { $0.path != nil }.count)/\(store.managers.count)", icon: "shippingbox")
                }
                HStack {
                    Button("Rechercher les mises à jour") { Task { await store.scan() } }.buttonStyle(.borderedProminent)
                    Button("Tout mettre à jour…") { store.prepareUpdates(all: true) }.disabled(store.updatable.isEmpty)
                }.disabled(store.busy)
                if let date = store.lastScan { Text("Dernière recherche : \(date.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary) }
                Text("Gestionnaires de paquets").font(.headline)
                GroupBox {
                    ForEach(store.managers) { state in
                        HStack {
                            Image(systemName: state.path == nil ? "minus.circle" : "checkmark.circle.fill").foregroundStyle(state.path == nil ? Color.secondary : Color.green)
                            Text(state.manager.title).frame(width: 115, alignment: .leading)
                            Text(state.detail).foregroundStyle(.secondary).lineLimit(2)
                            Spacer()
                        }.font(.callout).padding(5).help(state.path ?? "Configurer le PATH dans Paramètres")
                        if state.id != store.managers.last?.id { Divider() }
                    }
                }
                Label("Les actions sans comparaison de version apparaissent séparément dans Mises à jour. macOS reste en consultation.", systemImage: "info.circle").font(.caption).foregroundStyle(.secondary)
            }.padding(24)
        }
    }
}
struct UpdatesView: View {
    @EnvironmentObject var store: AppStore
    @ViewState<String> private var query = ""
    var filtered: [Candidate] { store.items.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.manager.title.localizedCaseInsensitiveContains(query) } }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField("Rechercher un logiciel", text: $query).textFieldStyle(.roundedBorder)
                Button("Sélectionner les mises à jour") { store.selected = Set(store.updatable.map(\.id)) }
                Button("Aucune") { store.selected = [] }
            }.disabled(store.busy)
            HStack {
                Button("Mettre à jour la sélection…") { store.prepareUpdates() }.buttonStyle(.borderedProminent).disabled(store.busy || !store.items.contains(where: { store.selected.contains($0.id) && store.policy.reason($0) == nil }))
                Button("Actualiser Homebrew / taps") { Task { await store.refreshMetadata() } }.disabled(store.busy || store.environment.resolve("brew") == nil)
                Spacer()
                Button("macOS ↗") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!) }
            }
            if store.items.isEmpty {
                ContentUnavailableView("Aucun résultat", systemImage: "shippingbox", description: Text("Lancez une recherche. Consultez les états du tableau de bord et le journal en cas d’erreur."))
            } else {
                List {
                    Section("Mises à jour détectées") { ForEach(filtered.filter { !$0.maintenance }) { CandidateRow(item: $0) } }
                    Section("Maintenance à la demande · version distante non comparée") { ForEach(filtered.filter(\.maintenance)) { CandidateRow(item: $0) } }
                }.listStyle(.inset)
            }
            Text("La recherche Homebrew utilise les métadonnées locales. Actualisez-les pour obtenir les dernières versions. Les mises à jour peuvent exécuter les scripts des éditeurs.").font(.caption).foregroundStyle(.secondary)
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
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.name).font(.headline)
                    Text("\(item.manager.title) · \(item.kind)").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    if let status = store.statuses[item.id] { Text(status).font(.caption).foregroundStyle(status == "Échec" || status == "Bloqué" ? .orange : .secondary) }
                }
                if !item.current.isEmpty || !item.latest.isEmpty { Text(item.current + (item.latest.isEmpty ? "" : " → " + item.latest)).font(.system(.caption, design: .monospaced)) }
                if let blocked { Label(blocked, systemImage: "lock").font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
                else if !item.note.isEmpty { Text(item.note).font(.caption).foregroundStyle(.secondary) }
            }
        }.padding(.vertical, 7)
    }
}
struct CleanupView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Un peu d’espace en plus.").font(.largeTitle.bold())
                HStack {
                    StatCard(title: "Disponible", value: bytes(store.diskFree), icon: "internaldrive")
                    StatCard(title: "Variation du dernier nettoyage", value: bytes(store.recovered), icon: "arrow.up.right")
                }
                Picker("Mode", selection: $store.cleanupDeep) { Text("Standard").tag(false); Text("Approfondi").tag(true) }.pickerStyle(.segmented)
                GroupBox(store.cleanupDeep ? "Nettoyage approfondi" : "Nettoyage standard") {
                    VStack(alignment: .leading, spacing: 12) {
                        Label(store.cleanupDeep ? "Tous les téléchargements Homebrew en cache" : "Téléchargements Homebrew en cache de plus de 7 jours", systemImage: "shippingbox")
                        ForEach(store.cleanupPlan) { item in
                            VStack(alignment: .leading) { Text(item.name); Text(item.command?.display ?? "").font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary) }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                }
                Text(store.cleanupDeep ? "Le mode approfondi supprime aussi les caches de modules et de fuzzing Go et vide les caches NPM et uv. Des téléchargements et compilations seront nécessaires lors des prochains usages." : "Le mode standard vérifie le cache NPM, vide les caches de compilation et de tests Go, purge pip et élague uv. uv peut retirer ses environnements de projet centralisés, qu’il recréera à la demande.")
                    .foregroundStyle(.secondary)
                Label("Aucune suppression d’images Docker, de VM, de modèles LLM ou de dossiers personnels. Aucun nettoyage global de ~/Library/Caches.", systemImage: "lock.shield").font(.callout)
                Button("Prévisualiser le nettoyage…") { store.previewCleanup() }.buttonStyle(.borderedProminent)
                Text("La variation d’espace est mesurée sur le volume ; elle peut inclure l’activité d’autres applications et être négative.").font(.caption).foregroundStyle(.secondary)
            }.padding(24).disabled(store.busy)
        }
    }
}
struct BrewfileView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(store.brewURL?.path ?? "Brewfile global introuvable").font(.system(.callout, design: .monospaced)).textSelection(.enabled)
            HStack {
                Button("Relire") { store.detect() }.disabled(store.busy)
                Button("Ouvrir dans l’éditeur") { if let url = store.brewURL { NSWorkspace.shared.open(url) } }.disabled(store.brewURL == nil)
                Spacer()
                Text("\(BrewfileReader.entries(store.brewText).count) déclarations littérales").foregroundStyle(.secondary)
            }
            ScrollView { Text(store.brewText.isEmpty ? "Aucun contenu à afficher." : store.brewText).font(.system(.callout, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding() }.background(.background, in: RoundedRectangle(cornerRadius: 8))
            Label("Lecture seule. Le Ruby du Brewfile et ses hooks ne sont jamais exécutés. Les déclarations Go alimentent les actions de maintenance ; les autres paquets sont détectés via leurs gestionnaires.", systemImage: "lock.doc").font(.caption).foregroundStyle(.secondary)
        }.padding(20)
    }
}
struct HistoryView: View {
    @EnvironmentObject var store: AppStore
    @ViewState<String> private var query = ""
    var body: some View {
        VStack {
            HStack { TextField("Filtrer l’historique", text: $query).textFieldStyle(.roundedBorder); Button("Ouvrir les journaux") { NSWorkspace.shared.open(store.logs) } }
            List(store.history.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }) { record in
                HStack(alignment: .top) {
                    Image(systemName: record.status == 0 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill").foregroundStyle(record.status == 0 ? .green : .orange)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(record.title).font(.headline)
                        Text("\(record.date.formatted()) · \(Int(record.duration)) s · code \(record.status)").font(.caption).foregroundStyle(.secondary)
                        Text(record.command).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                        if let delta = record.diskDelta { Text("Variation d’espace : \(bytes(delta))").font(.caption) }
                    }
                    Spacer()
                    Button("Journal") { NSWorkspace.shared.open(URL(fileURLWithPath: record.logFile)) }
                }.padding(.vertical, 5)
            }.overlay { if store.history.isEmpty { ContentUnavailableView("Aucune opération", systemImage: "clock") } }
        }.padding(20)
    }
}
struct SettingsView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        Form {
            Section("Environnement") {
                TextField("Dossiers PATH supplémentaires (séparés par :)", text: $store.additionalPATH)
                Text("Chemins absolus uniquement. Les dossiers courants de Homebrew, NPM, Go, Rust et ~/.local/bin sont détectés sans charger .zshrc.").font(.caption).foregroundStyle(.secondary)
                Button("Redétecter les outils") { store.detect() }
                LabeledContent("Brewfile", value: store.brewURL?.path ?? "Absent")
                DisclosureGroup("PATH effectif") { Text(store.environment.values["PATH"] ?? "").font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
            }
            Section("Protection du Mac professionnel") {
                Text("Les composants de sécurité et VPN connus sont toujours bloqués. Ajoutez les noms des autres logiciels gérés par votre entreprise ci-dessous, un motif par ligne. Les applications graphiques restent bloquées tant que leur identifiant exact n’est pas autorisé.").font(.callout)
                Text("Exclusions supplémentaires").font(.headline)
                TextEditor(text: $store.exclusionsText).font(.system(.callout, design: .monospaced)).frame(height: 70).border(.separator)
                Text("Applications vérifiées comme non gérées (identifiants exacts, un par ligne)").font(.headline)
                TextEditor(text: $store.approvedText).font(.system(.callout, design: .monospaced)).frame(height: 70).border(.separator)
                Text("Exemple : brew:cask:rectangle. Pour mas, copiez l’identifiant affiché dans Mises à jour. Une autorisation ne contourne jamais les exclusions sensibles, les contrôles de dépendances et les restrictions d’installateur.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Application") {
                Picker("Apparence", selection: $store.appearance) { Text("Système").tag("system"); Text("Clair").tag("light"); Text("Sombre").tag("dark") }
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
            ScrollView { VStack(alignment: .leading, spacing: 12) { ForEach(store.pending) { item in
                VStack(alignment: .leading) { Text(item.name).font(.headline); Text(item.command?.display ?? "").font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
            } } }.frame(maxHeight: 300)
            HStack { Spacer(); Button("Annuler", role: .cancel) { store.confirmUpdates = false }; Button("Exécuter") { store.confirmUpdates = false; Task { await store.executePending() } }.buttonStyle(.borderedProminent) }
        }.padding(24).frame(width: 620)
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
            HStack { Spacer(); Button("Annuler", role: .cancel) { store.confirmCleanup = false }; Button("Supprimer les caches", role: .destructive) { store.confirmCleanup = false; Task { await store.clean() } }.buttonStyle(.borderedProminent) }
        }.padding(24).frame(width: 640)
    }
}
