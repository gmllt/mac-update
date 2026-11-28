import SwiftUI
import AppKit
import MacUpdaterCore

/// Shared visual tokens. Surfaces and text adapt to the effective macOS appearance.
enum AppDesign {
    static let accent = Color(nsColor: .systemBlue)
    private static func statusColor(_ name: String, base: NSColor) -> Color {
        Color(nsColor: NSColor(name: NSColor.Name(name)) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return base.blended(withFraction: dark ? 0.08 : 0.35, of: dark ? .white : .black) ?? base
        })
    }
    static let success = statusColor("MacUpdaterSuccess", base: .systemGreen)
    static let warning = statusColor("MacUpdaterWarning", base: .systemOrange)
    static let error = statusColor("MacUpdaterError", base: .systemRed)
    static let canvas = Color(nsColor: NSColor(name: "UpmantleCanvas") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.105, green: 0.113, blue: 0.125, alpha: 1)
            : .textBackgroundColor
    })
    // A quiet, visibly raised neutral surface, as on the identity boards.
    static let surface = Color(nsColor: NSColor(name: "UpmantleSurface") { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return dark ? NSColor(srgbRed: 0.165, green: 0.176, blue: 0.188, alpha: 1) : NSColor(srgbRed: 0.961, green: 0.961, blue: 0.969, alpha: 1)
    })
    static let separator = Color(nsColor: .separatorColor)
    static let radius: CGFloat = 12
    static let pageInset: CGFloat = 28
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
        .padding(14)
        .softCard()
    }
}

struct BrandMark: View {
    var size: CGFloat = 38
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        Image(nsImage: colorScheme == .dark ? BrandArtwork.darkApplicationImage : BrandArtwork.applicationImage)
            .resizable().interpolation(.high).scaledToFit()
            .frame(width: size, height: size).accessibilityHidden(true)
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
        Label(L10n.display(title), systemImage: status.symbol)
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
                else { Image(systemName: "checkmark.circle").foregroundStyle(.secondary).frame(width: 18) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.display(store.current)).font(.callout.weight(.medium)).lineLimit(1).help(L10n.display(store.current))
                    if store.busy { Text(L10n.text("%@ sur %@ opérations terminées", String(describing: store.completed), String(describing: store.total))).font(.caption).foregroundStyle(.secondary).monospacedDigit() }
                }
                Spacer(minLength: 12)
                if store.busy {
                    Button(store.stopRequested ? L10n.text("Arrêt demandé") : store.current.hasPrefix("Recherche") ? L10n.text("Arrêter les recherches suivantes") : L10n.text("Arrêter après l’opération")) { store.stopRequested = true }.disabled(store.stopRequested).controlSize(.small)
                }
                Button { withAnimation(reduceMotion ? nil : AppDesign.motion) { showLogs.toggle() } } label: {
                    Label(showLogs ? L10n.text("Masquer le journal") : L10n.text("Journal"), systemImage: "rectangle.and.text.magnifyingglass")
                }.buttonStyle(.bordered).controlSize(.small).help(L10n.text("Afficher ou masquer le journal"))
            }
            if store.busy {
                HStack(spacing: 12) {
                    ProgressView(value: store.progress).tint(AppDesign.accent)
                    Text(L10n.text("%@ %", String(describing: Int(store.progress * 100)))).font(.caption).monospacedDigit().foregroundStyle(.secondary).frame(width: 40, alignment: .trailing)
                }
                .animation(reduceMotion ? nil : AppDesign.motion, value: store.completed)
            }
            if showLogs {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.log.isEmpty ? L10n.text("Aucune opération dans cette session.") : store.log)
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
                    Text(L10n.text("Journal complet conservé sur disque")).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(L10n.text("Ouvrir les journaux"), systemImage: "folder") { NSWorkspace.shared.open(store.logs) }.controlSize(.small)
                }
            }
        }.padding(.horizontal, 20).padding(.vertical, 14)

    }
}

// Standard macOS buttons keep content actions legible in every appearance.
// Glass belongs to the menu popover and system navigation, not every card.
struct PrimaryAction: ViewModifier {
    func body(content: Content) -> some View { content.buttonStyle(.borderedProminent) }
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
    func body(content: Content) -> some View { content.buttonStyle(.bordered) }
}
struct SoftCard: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    func body(content: Content) -> some View {
        content
            .background(AppDesign.surface, in: RoundedRectangle(cornerRadius: AppDesign.radius))
            .overlay { RoundedRectangle(cornerRadius: AppDesign.radius).strokeBorder(AppDesign.separator.opacity(contrast == .increased ? 1 : 0.45), lineWidth: contrast == .increased ? 1 : 0.5) }
    }
}
extension View {
    func floatingGlass() -> some View { modifier(FloatingGlass()) }
    func softCard() -> some View { modifier(SoftCard()) }
    func secondaryAction() -> some View { modifier(SecondaryAction()) }
}

struct WorkspaceBackground: View {
    var body: some View { AppDesign.canvas.ignoresSafeArea().accessibilityHidden(true) }
}

struct PageIntro: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 28, weight: .bold))
            Text(subtitle).font(.callout).foregroundStyle(.secondary)
        }.padding(.bottom, 6)
    }
}

struct SettingsHeading: View {
    let title: String
    let symbol: String
    var body: some View {
        HStack(spacing: 10) {
            FeatureIcon(symbol: symbol, size: 34)
            Text(title).font(.headline).foregroundStyle(.primary)
        }.textCase(nil).padding(.vertical, 4)
    }
}

/// Shared quiet accent tile, used for navigation and feature entry points.
struct FeatureIcon: View {
    let symbol: String
    var size: CGFloat = 36
    var body: some View {
        Image(systemName: symbol).font(.system(size: size * 0.5, weight: .regular))
            .foregroundStyle(AppDesign.accent)
            .frame(width: size, height: size)
            .background(AppDesign.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: size * 0.27))
            .accessibilityHidden(true)
    }
}
struct QuickAccessCard: View {
    let title: String
    let subtitle: String
    let detail: String
    let symbol: String
    let actionTitle: String
    let action: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            FeatureIcon(symbol: symbol)
            Text(title).font(.headline)
            Text(subtitle).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 36, alignment: .topLeading)
            Text(detail).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            Button(action: action) { Label(actionTitle, systemImage: "chevron.right") }
                .secondaryAction().controlSize(.regular)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(20).softCard()
    }
}
