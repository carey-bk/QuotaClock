import SwiftUI
import WidgetKit
import QuotaCore

/// WidgetKit archives this background. Live glass/material belongs to the system widget host,
/// not to the full-color card; an opaque base keeps text legible in both macOS appearances.
struct WidgetCardBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(LinearGradient(colors: [Color(red: 0.18, green: 0.19, blue: 0.20), Color(red: 0.10, green: 0.11, blue: 0.12)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.24), .white.opacity(0.035), .white.opacity(0.10)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.7)
            }
    }
}

/// The same foreground is used by the extension and by the offline appearance checks.
struct WidgetCardContent: View {
    let provider: ProviderQuota?
    var tokens: TokenDays?
    let family: WidgetFamily
    let language: AppLanguage
    let renderingMode: WidgetRenderingMode
    var now: Date = .now
    var body: some View {
        let size: SourceCard.Size = family == .systemSmall ? .small : family == .systemMedium ? .medium : .large
        WidgetScale(base: SourceCard.base(size)) { scale in
            SourceCard(provider: provider, tokens: tokens, size: size, language: language, now: now, scale: scale, ink: CardInk(tinted: renderingMode != .fullColor))
        }
    }
}

/// Every source in one widget. The large one adds what all of them used.
struct OverviewWidgetContent: View {
    let snapshot: QuotaSnapshot?
    let family: WidgetFamily
    let language: AppLanguage
    let renderingMode: WidgetRenderingMode
    var now: Date = .now
    private static let padding: CGFloat = 15, footer: CGFloat = 64, gap: CGFloat = 12
    var body: some View {
        let providers = snapshot?.overviewProviders ?? [], large = family != .systemMedium, ink = CardInk(tinted: renderingMode != .fullColor)
        if providers.isEmpty { WidgetCardContent(provider: nil, family: family, language: language, renderingMode: renderingMode, now: now) }
        else {
            let sources = providers.map { SourcePresentation($0, now: now) }
            let connected = providers.reduce(into: [(id: String, title: String)]()) { list, provider in
                if !list.contains(where: { $0.id == provider.baseProviderID }) { list.append((provider.baseProviderID, SourcePresentation.title(provider))) }
            }
            WidgetScale(base: SourceCard.base(large ? .large : .medium)) { scale in
                GeometryReader { area in
                    let services = large ? snapshot?.tokens?.services(connected, now: now) ?? [] : [], used = services.isEmpty ? 0 : (Self.footer + Self.gap * 2) * scale
                    let room = area.size.height - used, shown = Array(sources.prefix(max(1, Int((room / scale - 15) / 29))))
                    VStack(spacing: Self.gap * scale) {
                        // A few sources keep the height of a line instead of drifting apart.
                        SourceList(sources: shown, height: min(room, (15 + 58 * CGFloat(shown.count)) * scale), language: language, now: now, scale: scale, ink: ink)
                        if !services.isEmpty {
                            Rectangle().fill(ink.rule).frame(height: scale)
                            TokenSummary(services: services, connected: connected.map(\.id), language: language, scale: scale, ink: ink).frame(maxHeight: 104 * scale)
                        }
                    }.frame(maxHeight: .infinity, alignment: .top)
                }.padding(.horizontal, (Self.padding + 1) * scale).padding(.vertical, Self.padding * scale)
            }
        }
    }
}

/// Lays text out at the size the widget really has, instead of stretching a finished picture.
private struct WidgetScale<Content: View>: View {
    let base: CGSize
    @ViewBuilder let content: (CGFloat) -> Content
    var body: some View {
        GeometryReader { area in
            content(max(0.45, min(area.size.width / base.width, area.size.height / base.height))).frame(width: area.size.width, height: area.size.height)
        }
    }
}
