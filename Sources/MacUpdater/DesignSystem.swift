import SwiftUI
import AppKit

/// Shared visual tokens. Surfaces and text adapt to the effective macOS appearance.
enum AppDesign {
    static let accent = Color(nsColor: NSColor(name: "MacUpdaterAccent") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.35, green: 0.67, blue: 1, alpha: 1)
            : NSColor(srgbRed: 0.08, green: 0.39, blue: 0.85, alpha: 1)
    })
    private static func statusColor(_ name: String, base: NSColor) -> Color {
        Color(nsColor: NSColor(name: NSColor.Name(name)) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return base.blended(withFraction: dark ? 0.08 : 0.35, of: dark ? .white : .black) ?? base
        })
    }
    static let success = statusColor("MacUpdaterSuccess", base: .systemGreen)
    static let warning = statusColor("MacUpdaterWarning", base: .systemOrange)
    static let error = statusColor("MacUpdaterError", base: .systemRed)
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let surface = Color(nsColor: .controlBackgroundColor)
    static let separator = Color(nsColor: .separatorColor)
    static let radius: CGFloat = 20
    static let pageInset: CGFloat = 24
    static let gap: CGFloat = 20
    static let motion = Animation.easeInOut(duration: 0.18)
    static func scheme(_ preference: String) -> ColorScheme? {
        preference == "dark" ? .dark : preference == "light" ? .light : nil
    }
}

struct AppCardStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            configuration.label.font(.headline)
            configuration.content.frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .softCard()
    }
}

struct BrandMark: View {
    var size: CGFloat = 38
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24)
                .fill(LinearGradient(colors: [Color(red: 0.18, green: 0.70, blue: 0.99), Color(red: 0.08, green: 0.32, blue: 0.94)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Image(systemName: "arrow.clockwise").font(.system(size: size * 0.62, weight: .semibold)).foregroundStyle(.white)
            Image(systemName: "arrow.up").font(.system(size: size * 0.25, weight: .bold)).foregroundStyle(.white).offset(y: size * 0.03)
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}

enum VisualStatus {
    case waiting, running, success, warning, error
    init(_ value: String) {
        switch value {
        case "En cours", "Vérification": self = .running
        case "Terminé": self = .success
        case "Bloqué", "Arrêt demandé": self = .warning
        case "Échec": self = .error
        default: self = .waiting
        }
    }
    var symbol: String {
        switch self {
        case .waiting: return "clock"
        case .running: return "arrow.triangle.2.circlepath"
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }
    var color: Color {
        switch self {
        case .waiting: return .secondary
        case .running: return AppDesign.accent
        case .success: return AppDesign.success
        case .warning: return AppDesign.warning
        case .error: return AppDesign.error
        }
    }
}
struct StatusBadge: View {
    let title: String
    let status: VisualStatus
    var body: some View {
        Label(title, systemImage: status.symbol)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(status.color)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(status.color.opacity(0.10), in: Capsule())
            .fixedSize()
            .accessibilityLabel(title)
    }
}

struct RunPanel: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var showLogs: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if store.busy { ProgressView().controlSize(.small).frame(width: 18) }
                else { Image(systemName: "checkmark.circle").foregroundStyle(AppDesign.accent).frame(width: 18) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.current).font(.callout.weight(.medium)).lineLimit(1).help(store.current)
                    if store.busy { Text("\(store.completed) sur \(store.total) opérations terminées").font(.caption).foregroundStyle(.secondary).monospacedDigit() }
                }
                Spacer(minLength: 12)
                if store.busy {
                    Button(store.stopRequested ? "Arrêt demandé" : "Arrêter après l’opération") { store.stopRequested = true }.disabled(store.stopRequested).controlSize(.small)
                }
                Button { withAnimation(reduceMotion ? nil : AppDesign.motion) { showLogs.toggle() } } label: {
                    Label(showLogs ? "Masquer les détails" : "Voir les détails", systemImage: "text.alignleft")
                }.buttonStyle(.bordered).controlSize(.small).help("Afficher ou masquer le journal")
            }
            if store.busy {
                HStack(spacing: 12) {
                    ProgressView(value: store.progress).tint(AppDesign.accent)
                    Text("\(Int(store.progress * 100)) %").font(.caption).monospacedDigit().foregroundStyle(.secondary).frame(width: 40, alignment: .trailing)
                }
                .animation(reduceMotion ? nil : AppDesign.motion, value: store.completed)
            }
            if showLogs {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.log.isEmpty ? "Aucune opération dans cette session." : store.log)
                                .font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Color.clear.frame(height: 1).id("end")
                        }.padding(12)
                    }
                    .frame(height: 170)
                    .background(AppDesign.surface, in: RoundedRectangle(cornerRadius: 8))
                    .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(AppDesign.separator.opacity(0.45), lineWidth: 0.5) }
                    .onChange(of: store.log) { _, _ in proxy.scrollTo("end") }
                }
                HStack {
                    Text("Journal complet conservé sur disque").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Ouvrir les journaux", systemImage: "folder") { NSWorkspace.shared.open(store.logs) }.controlSize(.small)
                }
            }
        }.padding(.horizontal, 20).padding(.vertical, 14)

    }
}

struct PrimaryAction: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ViewBuilder func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *), !reduceTransparency {
            content.buttonStyle(.glassProminent)
        } else {
            content.buttonStyle(.borderedProminent)
        }
        #else
        content.buttonStyle(.borderedProminent)
        #endif
    }
}
extension View {
    func primaryAction() -> some View { modifier(PrimaryAction()) }
}

/// Glass is reserved for floating controls; reading surfaces stay quiet and opaque.
struct FloatingGlass: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ViewBuilder func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *), !reduceTransparency {
            content.background {
                Color.clear.glassEffect(.regular, in: .rect(cornerRadius: 20))
            }
        } else {
            fallback(content)
        }
        #else
        fallback(content)
        #endif
    }
    @ViewBuilder private func fallback(_ content: Content) -> some View {
        if reduceTransparency {
            content.background(AppDesign.surface, in: RoundedRectangle(cornerRadius: 20))
        } else {
            content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
    }
}
struct SecondaryAction: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ViewBuilder func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *), !reduceTransparency { content.foregroundStyle(Color(nsColor: .labelColor)).buttonStyle(.glass) }
        else { content.buttonStyle(.bordered) }
        #else
        content.buttonStyle(.bordered)
        #endif
    }
}
struct SoftCard: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    func body(content: Content) -> some View {
        content
            .background(AppDesign.surface, in: RoundedRectangle(cornerRadius: AppDesign.radius))
            .overlay { RoundedRectangle(cornerRadius: AppDesign.radius).strokeBorder(AppDesign.separator.opacity(contrast == .increased ? 1 : 0.35), lineWidth: contrast == .increased ? 1 : 0.5) }
    }
}
extension View {
    func floatingGlass() -> some View { modifier(FloatingGlass()) }
    func softCard() -> some View { modifier(SoftCard()) }
    func secondaryAction() -> some View { modifier(SecondaryAction()) }
}

struct WorkspaceBackground: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var body: some View {
        ZStack(alignment: .topTrailing) {
            AppDesign.canvas
            if !reduceTransparency {
                RadialGradient(colors: [AppDesign.accent.opacity(0.07), .clear], center: .topTrailing, startRadius: 0, endRadius: 650)
            }
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}

struct MacStatusArtwork: View {
    let busy: Bool
    let checked: Bool
    var body: some View {
        ZStack {
            Circle().fill(AppDesign.accent.opacity(0.035)).frame(width: 164, height: 164)
            Circle().stroke(AppDesign.accent.opacity(0.10), lineWidth: 1).frame(width: 136, height: 136)
            Image(systemName: "laptopcomputer").font(.system(size: 76, weight: .ultraLight)).foregroundStyle(AppDesign.accent)
            Image(systemName: busy ? "arrow.triangle.2.circlepath" : checked ? "checkmark" : "arrow.down")
                .font(.system(size: 20, weight: .semibold)).foregroundStyle(AppDesign.accent)
                .frame(width: 44, height: 44).floatingGlass().offset(x: 45, y: 35)
        }.frame(width: 180, height: 180).accessibilityHidden(true)
    }
}

struct PageIntro: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 26, weight: .semibold, design: .rounded))
            Text(subtitle).font(.callout).foregroundStyle(.secondary)
        }.padding(.bottom, 6)
    }
}
