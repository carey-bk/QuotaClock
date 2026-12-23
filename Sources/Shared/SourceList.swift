import SwiftUI
import QuotaCore

/// Several sources, one line each, under common headings. Used by the overview widget and the screen saver.
struct SourceList: View {
    static let baseWidth: CGFloat = 360
    let sources: [SourcePresentation]
    let height: CGFloat
    let language: AppLanguage
    let now: Date
    var scale: CGFloat = 1
    var ink = CardInk()
    private var t: WindowText { WindowText(language: language) }
    private func s(_ value: CGFloat) -> CGFloat { value * scale }
    private static let cell: CGFloat = 86, spacing: CGFloat = 13, heading: CGFloat = 15

    var body: some View {
        let row = (height - s(Self.heading)) / CGFloat(max(1, sources.count))
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: s(Self.spacing)) {
                Text(t("Quota")).frame(maxWidth: .infinity, alignment: .leading)
                ForEach(["5-hour", "Weekly"], id: \.self) { Text(t($0)).frame(width: s(Self.cell), alignment: .leading) }
            }.font(.system(size: s(10), weight: .medium)).foregroundStyle(ink.muted).lineLimit(1).frame(height: s(Self.heading), alignment: .top)
            ForEach(sources) { line($0).frame(height: row) }
        }.foregroundStyle(ink.main)
    }
    private func line(_ source: SourcePresentation) -> some View {
        HStack(spacing: s(Self.spacing)) {
            SourceName(source: source, size: s(14), language: language).frame(maxWidth: .infinity, alignment: .leading)
            figures(source)
        }.accessibilityElement(children: .ignore).accessibilityLabel(spoken(source))
    }
    /// One sentence for the whole line. Putting it together from every text on it took half the time of drawing a widget.
    private func spoken(_ source: SourcePresentation) -> String {
        var parts = [[source.title, source.nickname].compactMap { $0 }.joined(separator: " ")]
        func add(_ window: QuotaWindowPresentation?, _ name: String) {
            guard let window else { return }
            let reset = window.resetAt.flatMap { $0 > now && !window.notStarted ? QuotaFormat.countdown(to: $0, now: now) : nil }
            parts.append([t(name) + " " + QuotaFormat.percentage(window.remaining), reset].compactMap { $0 }.joined(separator: " "))
        }
        switch source.status {
        case .signInRequired(nil): parts.append(t("Sign In Required"))
        case .empty(let reason): parts.append(t(reason))
        default:
            if let columns = source.rowColumns { add(columns.fiveHour, "5-hour"); add(columns.weekly, "Weekly") }
            else if let window = source.primary { add(window, window.name) }
            else { parts.append((source.headline ?? "—") + " " + t(source.headlineLabel)) }
        }
        return parts.joined(separator: ", ")
    }
    @ViewBuilder private func figures(_ source: SourcePresentation) -> some View {
        let wide = s(Self.cell * 2 + Self.spacing)
        switch source.status {
        case .signInRequired(nil): quiet(t("Sign In Required")).frame(width: wide, alignment: .leading)
        case .empty(let reason): quiet(t(reason)).frame(width: wide, alignment: .leading)
        default:
            HStack(spacing: s(Self.spacing)) {
                if let columns = source.rowColumns {
                    slot(columns.fiveHour); slot(columns.weekly)
                } else if let window = source.primary {
                    cell(window, note: t(window.name)); slot(nil)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: s(6)) {
                        Text(source.headline ?? "—").font(.system(size: s(16), design: .serif)).monospacedDigit()
                        quiet(t(source.headlineLabel))
                    }.lineLimit(1).minimumScaleFactor(0.7).frame(width: wide, alignment: .leading)
                }
            }.opacity(source.isOutdated(at: now) ? 0.55 : 1)
        }
    }
    private func quiet(_ text: String) -> some View { Text(text).font(.system(size: s(10.5))).foregroundStyle(ink.muted).lineLimit(1).minimumScaleFactor(0.75) }
    @ViewBuilder private func slot(_ window: QuotaWindowPresentation?) -> some View {
        if let window {
            let reset = window.resetAt.flatMap { $0 > now && !window.notStarted ? $0 : nil }
            cell(window, note: reset.map { QuotaFormat.countdown(to: $0, now: now) })
        } else { Color.clear.frame(width: s(Self.cell), height: 1) }
    }
    private func cell(_ window: QuotaWindowPresentation, note: String?) -> some View {
        VStack(alignment: .leading, spacing: s(3)) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(QuotaFormat.percentage(window.remaining)).font(.system(size: s(16), design: .serif)).monospacedDigit().foregroundStyle(ink.quota(window)).fixedSize()
                Spacer(minLength: s(3))
                if let note { Text(note).font(.system(size: s(10))).monospacedDigit().foregroundStyle(ink.muted).minimumScaleFactor(0.75) }
            }.lineLimit(1)
            QuotaBar(remaining: window.remaining, tint: ink.quota(window), height: s(3), track: ink.track)
        }.frame(width: s(Self.cell))
    }
}

/// Every service's tokens together: today, the week and who used them.
struct TokenSummary: View {
    let services: [ServiceTokens]
    /// Every connected service, so that a colour does not depend on who is in the chart.
    let connected: [String]
    let language: AppLanguage
    var scale: CGFloat = 1
    var ink = CardInk()
    private var t: WindowText { WindowText(language: language) }
    private func s(_ value: CGFloat) -> CGFloat { value * scale }
    private func sum(_ values: [Int64]) -> Int64 { values.reduce(0, +) }
    private func color(_ service: ServiceTokens) -> Color { services.count > 1 ? ink.service(service.id, among: connected) : ink.bars }

    var body: some View {
        HStack(alignment: .bottom, spacing: s(16)) {
            VStack(alignment: .leading, spacing: s(6)) {
                HStack(alignment: .top, spacing: s(16)) {
                    figure(t("Today's tokens"), sum(services.compactMap { $0.days.last?.tokens }))
                    figure(t("Last %d days", 7), sum(services.map(\.total)))
                }
                Spacer(minLength: 0)
                HStack(spacing: s(9)) {
                    ForEach(services.prefix(4)) { service in
                        HStack(spacing: s(3.5)) {
                            RoundedRectangle(cornerRadius: s(1.5)).fill(color(service)).frame(width: s(6), height: s(6))
                            Text(service.title)
                        }
                    }
                }.font(.system(size: s(9))).foregroundStyle(ink.muted).lineLimit(1).minimumScaleFactor(0.7)
            }.frame(maxWidth: .infinity, alignment: .leading)
            bars.frame(width: s(104))
        }.foregroundStyle(ink.main).accessibilityElement(children: .ignore)
            .accessibilityLabel("\(t("Today's tokens")) \(t.tokens(sum(services.compactMap { $0.days.last?.tokens }))), \(t("Last %d days", 7)) \(t.tokens(sum(services.map(\.total))))" as String)
    }
    private func figure(_ title: String, _ tokens: Int64) -> some View {
        VStack(alignment: .leading, spacing: s(1)) {
            Text(title).font(.system(size: s(10))).foregroundStyle(ink.muted)
            Text(t.tokens(tokens)).font(.system(size: s(19), design: .serif)).monospacedDigit()
        }.lineLimit(1).minimumScaleFactor(0.7)
    }
    private var bars: some View {
        let count = services.first?.days.count ?? 0
        let totals = (0..<count).map { day in sum(services.map { $0.days[day].tokens }) }, top = Double(max(1, totals.max() ?? 1))
        return GeometryReader { area in
            HStack(alignment: .bottom, spacing: s(4)) {
                ForEach(0..<count, id: \.self) { day in
                    VStack(spacing: s(1)) {
                        // The largest service stands at the bottom, where days compare best.
                        ForEach(services.reversed()) { service in
                            let height = area.size.height * Double(service.days[day].tokens) / top
                            if height > 0 { RoundedRectangle(cornerRadius: min(s(1.5), height / 2)).fill(color(service)).frame(height: max(s(1), height - s(1))) }
                        }
                        if totals[day] == 0 { Capsule().fill(ink.track).frame(height: s(2)) }
                    }.frame(maxWidth: .infinity)
                }
            }.frame(width: area.size.width, height: area.size.height, alignment: .bottom)
        }.accessibilityHidden(true)
    }
}
