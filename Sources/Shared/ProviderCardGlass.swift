import SwiftUI
import QuotaCore

enum ProviderCardTokens {
    static let ink = Color(red: 0.95, green: 0.95, blue: 0.92)
    static let muted = Color(red: 0.70, green: 0.71, blue: 0.70)
    static let accent = Color(red: 0.80, green: 0.82, blue: 0.77)
    static let panel = Color(red: 0.15, green: 0.16, blue: 0.17)
    static let rule = Color.white.opacity(0.19)
    /// Reserved for data that needs attention: sign-in required or a stopped refresh.
    static let warning = Color(red: 0.96, green: 0.72, blue: 0.42)
    static let radius: CGFloat = 22
    static let label = Font.system(size: 9, weight: .semibold, design: .rounded)
    static func title(_ density: ProviderCardDensity, scale: CGFloat, language: AppLanguage = .english) -> Font {
        .system(size: (density == .compact ? 14 : density == .medium || density == .menuHero || density == .ambientRail ? 14 : 31) * scale,
                weight: .regular, design: .serif)
    }
    static func metric(_ density: ProviderCardDensity, scale: CGFloat, oneWindow: Bool, language: AppLanguage = .english) -> Font {
        .system(size: (density == .compact ? 48 : density == .medium || density == .menuHero || density == .ambientRail ? 50 : oneWindow ? 104 : 84) * scale,
                weight: .regular, design: .serif)
    }
}

/// Shared glass treatment for the app and screen saver; WidgetKit supplies its own host background.
struct GlassCardBackground: View {
    var radius: CGFloat = ProviderCardTokens.radius
    var readabilityShade: Double = 0
    var saverPanel = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        // Screen saver glass is always dark; everything else follows the system appearance.
        let light = scheme == .light && !saverPanel
        if reduceTransparency {
            // Opaque, but still on the same side of light and dark as the ink drawn over it.
            shape.fill(light ? Color(white: 0.95) : saverPanel ? Color(white: 0.14) : Color(red: 0.13, green: 0.14, blue: 0.15))
                .overlay(shape.strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
        } else if #available(macOS 26.0, *), saverPanel {
            shape.fill(Color.clear)
                .glassEffect(.clear.tint(Color.black.opacity(0.12)), in: shape)
                .background(shape.fill(Color(white: 0.035)))
                .overlay(shape.fill(Color.black.opacity(readabilityShade)))
                .overlay {
                    // A broad, low-contrast inner bevel suggests thickness without a white halo.
                    shape.strokeBorder(LinearGradient(stops: [
                        .init(color: .white.opacity(0.10), location: 0),
                        .init(color: .white.opacity(0.025), location: 0.22),
                        .init(color: .black.opacity(0.20), location: 0.56),
                        .init(color: .white.opacity(0.06), location: 1)
                    ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: radius * 0.30)
                    .blur(radius: radius * 0.07).clipShape(shape)
                }
                .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.16), .white.opacity(0.025), .white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: max(0.6, radius / 80)))
        } else if #available(macOS 26.0, *) {
            // System glass, untinted: it follows the panel's light or dark appearance and keeps
            // the system's own lensing and rim light. Ink comes from the semantic primary colour.
            // Over a plain window glass has nothing to bend, so depth carries the material:
            // a specular rim catching light at two corners and a soft cast shadow.
            shape.fill(Color.clear)
                .glassEffect(readabilityShade > 0 ? .regular.tint(Color.black.opacity(readabilityShade)) : .regular, in: shape)
                .overlay(shape.strokeBorder(LinearGradient(stops: [
                    .init(color: .white.opacity(light ? 0.95 : 0.34), location: 0),
                    .init(color: .white.opacity(light ? 0.18 : 0.06), location: 0.35),
                    .init(color: .white.opacity(light ? 0.05 : 0.02), location: 0.65),
                    .init(color: .white.opacity(light ? 0.6 : 0.18), location: 1)
                ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2))
                // Tight enough to stay inside the menu panel's few points of margin.
                .shadow(color: .black.opacity(light ? 0.2 : 0.36), radius: radius * 0.26, y: radius * 0.13)
        } else {
            shape.fill(.ultraThinMaterial)
                .overlay(shape.fill(light ? Color.white.opacity(0.55) : Color.black.opacity(0.57)))
                .overlay(shape.fill(Color.black.opacity(readabilityShade)))
                .clipShape(shape)
        }
    }
}
