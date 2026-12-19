import SwiftUI
import QuotaCore

/// Colours of a widget or screen saver card. Both are dark in either appearance, unless the system colours a widget itself.
struct CardInk: Equatable {
    var tinted = false
    var main: Color { tinted ? .primary : ProviderCardTokens.ink }
    var muted: Color { tinted ? .primary.opacity(0.72) : ProviderCardTokens.muted }
    var rule: Color { tinted ? .primary.opacity(0.22) : .white.opacity(0.14) }
    var track: Color { tinted ? .primary.opacity(0.18) : .white.opacity(0.13) }
    /// Only a low quota has a colour.
    func quota(_ window: QuotaWindowPresentation) -> Color { (tinted ? nil : window.tone.color(.dark)) ?? main }
    /// A widget that the system colours can only tell services apart by how strong they are.
    func service(_ id: String, among services: [String]) -> Color {
        guard tinted else { return ServiceInk.color(id, among: services, .dark) }
        return .primary.opacity(services.count < 2 ? 0.8 : [0.9, 0.55, 0.32, 0.18][min(3, services.firstIndex(of: id) ?? 3)])
    }
}

/// One source on a widget or the screen saver: how much is left, when it fills up again and what was used.
struct SourceCard: View {
    enum Size { case small, medium, large }
    static func base(_ size: Size) -> CGSize { CGSize(width: size == .small ? 170 : 360, height: size == .large ? 360 : 170) }

    let provider: ProviderQuota?
    var tokens: TokenDays?
    let size: Size
    let language: AppLanguage
    let now: Date
    var scale: CGFloat = 1
    var ink = CardInk()
    private var t: WindowText { WindowText(language: language) }
    private func s(_ value: CGFloat) -> CGFloat { value * scale }
    private func serif(_ value: CGFloat) -> Font { .system(size: s(value), design: .serif) }
    private func sans(_ value: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: s(value), weight: weight) }
    private func pick(_ small: CGFloat, _ medium: CGFloat, _ large: CGFloat) -> CGFloat { size == .small ? small : size == .medium ? medium : large }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let provider {
                let source = SourcePresentation(provider, now: now)
                header(source)
                if source.headline == nil { message(provider, source) }
                else { content(provider, source) }
            } else { message(nil, nil) }
        }
        .padding(.horizontal, s(pick(14, 16, 20))).padding(.vertical, s(pick(14, 14, 19)))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(ink.main).accessibilityElement(children: .combine)
    }

    // MARK: Heading

    private func header(_ source: SourcePresentation) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: s(6)) {
            SourceName(source: source, size: s(pick(14, 15, 25)), language: language)
            Spacer(minLength: s(4))
            if source.headline != nil { note(source).font(sans(pick(9, 10, 13))).foregroundStyle(ink.muted).lineLimit(1).fixedSize() }
        }.frame(height: s(pick(16, 18, 30)))
    }
    /// The plan, or why the figures are not current.
    @ViewBuilder private func note(_ source: SourcePresentation) -> some View {
        switch source.status {
        case .signInRequired: if size == .small { Image(systemName: "person.crop.circle") } else { Label(t("Sign In Required"), systemImage: "person.crop.circle") }
        case .stale(let date?) where source.isOutdated(at: now): if size == .small { Text(clock(date)) } else { Text(t("Last updated %@", clock(date))) }
        default: if size != .small, let plan = source.plan { Text(plan) }
        }
    }
    private func clock(_ date: Date) -> String { t.date(date, Calendar.current.isDate(date, inSameDayAs: now) ? "HH:mm" : "MM/dd HH:mm") }
    private func message(_ provider: ProviderQuota?, _ source: SourcePresentation?) -> some View {
        let signIn = source.map { if case .signInRequired = $0.status { true } else { false } } ?? false
        return VStack(alignment: .leading, spacing: s(5)) {
            Text(t(signIn ? "Sign In Required" : "No data yet")).font(serif(pick(17, 22, 30)))
            Text(t(provider?.health?.reason ?? "Open QuotaClock to refresh.")).font(sans(pick(10, 11, 14))).foregroundStyle(ink.muted).lineLimit(3)
        }.minimumScaleFactor(0.7).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: Figures

    @ViewBuilder private func content(_ provider: ProviderQuota, _ source: SourcePresentation) -> some View {
        let days = tokens?.days(of: provider, now: now) ?? [], stats = stats(provider, days)
        let extras = extras(source)
        Spacer(minLength: s(pick(0, 4, 15)))
        figures(source).opacity(source.isOutdated(at: now) ? 0.55 : 1)
        if size == .small { rows(provider, source, stats) }
        else {
            if !extras.isEmpty { VStack(spacing: s(9)) { ForEach(extras) { extra($0) } }.padding(.top, s(15)).opacity(source.isOutdated(at: now) ? 0.55 : 1) }
            Spacer(minLength: s(pick(0, 4, 13)))
            footer(provider, source, days, stats)
        }
    }
    private func name(_ window: QuotaWindowPresentation) -> String { window.span == .fiveHour ? t("5-hour") : window.span == .weekly ? t("Weekly") : t(window.name) }
    /// Nil for a window that has not begun, and once the reset has passed.
    private func countdown(_ window: QuotaWindowPresentation) -> String? {
        guard let reset = window.resetAt, !window.notStarted, reset > now else { return nil }
        return QuotaFormat.countdown(to: reset, now: now)
    }
    /// Figures of different size stand on one line, so the space below them is measured from their baseline.
    private func number(_ text: String, size value: CGFloat, color: Color) -> some View {
        Color.clear.frame(height: s(value * 0.71)).overlay(alignment: .bottomLeading) {
            Text(text).font(serif(value)).monospacedDigit().foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.3)
                .fixedSize(horizontal: false, vertical: true).alignmentGuide(.bottom) { $0[.firstTextBaseline] }
        }
    }
    private func figure(_ window: QuotaWindowPresentation, family: String? = nil, value: CGFloat, bar: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            number(QuotaFormat.percentage(window.remaining), size: value, color: ink.quota(window))
            caption([family, name(window)].compactMap { $0 }.joined(separator: " · "), countdown(window))
                .frame(height: s(pick(13, 13, 17))).padding(.top, s(pick(8, 8, 14))).padding(.bottom, s(pick(4, 4, 7)))
            QuotaBar(remaining: window.remaining, tint: ink.quota(window), height: s(bar), track: ink.track)
        }
    }
    /// Name and time shrink together, and only when both do not fit.
    private func caption(_ name: String, _ time: String?) -> some View {
        func line(_ factor: CGFloat) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: s(4)) { Text(name); Spacer(minLength: 0); if let time { Text(time).monospacedDigit().fixedSize() } }
                .font(sans(pick(11, 11, 14) * factor)).foregroundStyle(ink.muted).lineLimit(1)
        }
        return ViewThatFits(in: .horizontal) { line(1); line(0.86); line(0.74) }
    }
    /// The headline's window in front, its partner beside it. Without windows, the balance alone.
    @ViewBuilder private func figures(_ source: SourcePresentation) -> some View {
        if let lead = source.primary {
            let partner = source.rowWindows.first { $0.id != lead.id }
            if size == .small { figure(lead, family: source.rowFamily, value: partner == nil ? 58 : 50, bar: 5) }
            else if partner != nil || source.matrix != nil {
                HStack(alignment: .bottom, spacing: s(pick(0, 16, 18))) {
                    figure(lead, family: source.rowFamily, value: pick(0, 53, 84), bar: pick(0, 5, 7)).frame(width: s(pick(0, 146, 182)))
                    Rectangle().fill(ink.rule).frame(width: s(1))
                    if size == .medium, let matrix = source.matrix { grid(matrix) }
                    else if let partner { figure(partner, value: pick(0, 35, 45), bar: pick(0, 5, 7)) }
                }.fixedSize(horizontal: false, vertical: true)
            } else { figure(lead, value: pick(0, 62, 100), bar: pick(0, 6, 8)) }
        } else {
            // A balance has the whole width to itself: it may shrink, but a digit must never be cut off.
            VStack(alignment: .leading, spacing: s(pick(8, 9, 15))) {
                number(source.headline ?? "—", size: pick(40, 56, 86), color: ink.main)
                Text(t(source.headlineLabel)).font(sans(pick(11, 11, 14))).foregroundStyle(ink.muted).lineLimit(1)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    /// Every model family with its windows.
    private func grid(_ matrix: QuotaMatrix<QuotaWindowPresentation>) -> some View {
        VStack(alignment: .leading, spacing: s(8)) {
            HStack(spacing: s(10)) {
                Color.clear.frame(width: s(52), height: 1)
                ForEach(matrix.windows, id: \.self) { Text(t($0 == .fiveHour ? "5-hour" : "Weekly")).frame(maxWidth: .infinity, alignment: .leading) }
            }.font(sans(9)).foregroundStyle(ink.muted).lineLimit(1)
            ForEach(matrix.families, id: \.self) { family in
                HStack(alignment: .bottom, spacing: s(10)) {
                    Text(family).font(sans(10)).foregroundStyle(ink.muted).lineLimit(1).minimumScaleFactor(0.75).frame(width: s(52), alignment: .leading)
                    ForEach(matrix.windows, id: \.self) { window in
                        if let item = matrix.item(family, window) { cell(item, value: 15) } else { Color.clear.frame(height: 1) }
                    }
                }
            }
        }
    }
    private func cell(_ window: QuotaWindowPresentation, value: CGFloat, label: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: s(3)) {
            HStack(alignment: .firstTextBaseline, spacing: s(4)) {
                Text(QuotaFormat.percentage(window.remaining)).font(serif(value)).monospacedDigit().foregroundStyle(ink.quota(window)).fixedSize()
                if let label {
                    Text(label).font(sans(10)).foregroundStyle(ink.muted)
                    Spacer(minLength: 0)
                    if let left = countdown(window) { Text(left).font(sans(10)).monospacedDigit().foregroundStyle(ink.muted).fixedSize() }
                }
            }.lineLimit(1).minimumScaleFactor(0.8)
            QuotaBar(remaining: window.remaining, tint: ink.quota(window), height: s(3), track: ink.track)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Further windows

    private struct Extra: Identifiable { let name: String, windows: [QuotaWindowPresentation]; var id: String { name } }
    /// What the two large figures leave out: other model families, and windows for one model.
    private func extras(_ source: SourcePresentation) -> [Extra] {
        if let matrix = source.matrix {
            guard size == .large else { return [] }
            return matrix.families.filter { $0 != source.rowFamily }.map { family in Extra(name: family, windows: matrix.windows.compactMap { matrix.item(family, $0) }) }
        }
        let shown = Set(source.rowWindows.map(\.id) + [source.primary?.id].compactMap { $0 })
        return source.windows.filter { !shown.contains($0.id) }.prefix(size == .large ? 2 : 0).map { window in
            // "Fable Weekly" is a model and a period.
            let model = window.name.hasSuffix(" Weekly") ? String(window.name.dropLast(7)) : nil
            return Extra(name: model.map { $0 + " · " + t("Weekly") } ?? t(window.name), windows: [window])
        }
    }
    private func extra(_ extra: Extra) -> some View {
        HStack(alignment: .bottom, spacing: s(14)) {
            Text(extra.name).font(sans(12)).foregroundStyle(ink.muted).lineLimit(1).minimumScaleFactor(0.7).frame(width: s(82), alignment: .leading)
            ForEach(extra.windows) { cell($0, value: 16, label: $0.span == .other || extra.windows.count == 1 ? "" : name($0)) }
        }
    }

    // MARK: Small card

    @ViewBuilder private func rows(_ provider: ProviderQuota, _ source: SourcePresentation, _ stats: [Stat]) -> some View {
        VStack(spacing: s(5)) {
            if let partner = source.rowWindows.first(where: { $0.id != source.primary?.id }) {
                HStack(alignment: .firstTextBaseline, spacing: s(5)) {
                    Text(name(partner)).foregroundStyle(ink.muted)
                    Text(QuotaFormat.percentage(partner.remaining)).font(serif(15)).monospacedDigit().foregroundStyle(ink.quota(partner)).fixedSize()
                    Spacer(minLength: 0)
                    if let left = countdown(partner) { Text(left).monospacedDigit().foregroundStyle(ink.muted).fixedSize() }
                }
                QuotaBar(remaining: partner.remaining, tint: ink.quota(partner), height: s(4), track: ink.track)
            } else {
                ForEach(stats.prefix(2)) { stat in
                    HStack(alignment: .firstTextBaseline) { Text(stat.title).foregroundStyle(ink.muted); Spacer(minLength: s(4)); Text(stat.value).font(serif(13)).monospacedDigit() }
                }
            }
        }.font(sans(11)).lineLimit(1).minimumScaleFactor(0.75).padding(.top, s(12)).opacity(source.isOutdated(at: now) ? 0.55 : 1)
    }

    // MARK: Usage

    private struct Stat: Identifiable { let title: String, value: String; var note: String?; var id: String { title } }
    /// Most useful first, as cards show only as many as they have room for.
    private func stats(_ provider: ProviderQuota, _ days: [ServiceTokens.Day]) -> [Stat] {
        var stats: [Stat] = []
        func sum(_ count: Int) -> Int64 { days.suffix(count).reduce(0) { $0 + $1.tokens } }
        // Without a gift the balance is all topped up, so one figure says everything.
        if size != .small, let balance = provider.primaryBalance, let granted = balance.granted, granted > 0 {
            if let paid = balance.toppedUp { stats.append(Stat(title: t("Topped up"), value: balance.formatted(paid))) }
            stats.append(Stat(title: t("Granted"), value: balance.formatted(granted)))
        }
        let cost = provider.selectedProduct?.meters.first { $0.id == "local.today.cny" && ($0.resetAt ?? .distantPast) > now }
        if days.contains(where: { $0.tokens > 0 }) {
            stats += [Stat(title: t("Today"), value: t.tokens(days.last?.tokens ?? 0)), Stat(title: t("Last %d days", 7), value: t.tokens(sum(7)))]
        }
        if let count = provider.bankResetCount {
            let expires = count > 0 ? provider.bankResetExpiresAt.flatMap { $0 > now ? t("Until %@", t.date($0, size == .large ? "MM/dd HH:mm" : "MM/dd")) : nil } : nil
            stats.append(Stat(title: t("Reset credits"), value: String(count), note: expires))
        }
        if let cost { stats.append(Stat(title: t("Estimated CNY"), value: cost.formattedValue)) }
        // Days counted from logs reach back only as far as the logs do.
        if let usage = provider.usage, usage.totalDays == nil, let total = usage.totalTokens { stats.append(Stat(title: t("All time"), value: t.tokens(total))) }
        return stats
    }
    private func stat(_ stat: Stat) -> some View {
        VStack(alignment: .leading, spacing: s(pick(0, 1, 3))) {
            Text(stat.title).font(sans(pick(0, 9, 11))).foregroundStyle(ink.muted).frame(height: s(pick(0, 11, 14))) // A shortened title must not lift its figure.
            HStack(alignment: .firstTextBaseline, spacing: s(5)) {
                Text(stat.value).font(serif(pick(0, 15, 20))).monospacedDigit()
                if size == .medium, let note = stat.note { Text(note).font(sans(9)).monospacedDigit().foregroundStyle(ink.muted) }
            }
            if size == .large, let note = stat.note {
                // Runs on into the next column, which has no note of its own, instead of widening this one.
                Color.clear.frame(height: s(12)).overlay(alignment: .leading) { Text(note).font(sans(9.5)).monospacedDigit().foregroundStyle(ink.muted).fixedSize() }
            }
        }.lineLimit(1).minimumScaleFactor(0.7)
    }
    @ViewBuilder private func footer(_ provider: ProviderQuota, _ source: SourcePresentation, _ days: [ServiceTokens.Day], _ stats: [Stat]) -> some View {
        let color = ink.service(provider.baseProviderID, among: ink.tinted ? [provider.baseProviderID] : tokens.map { $0.services.keys.sorted() } ?? [provider.baseProviderID])
        let drawn = days.contains { $0.tokens > 0 }, trend = provider.trend.flatMap { Set($0.values).count > 1 ? $0 : nil }
        if size == .medium, !stats.isEmpty {
            HStack(alignment: .top, spacing: s(10)) {
                ForEach(stats.prefix(3)) { stat($0).frame(maxWidth: .infinity, alignment: .leading) }
                if drawn { TokenBars(days: Array(days.suffix(7)), color: color, track: ink.track, spacing: s(3)).frame(width: s(82), height: s(28)) }
            }.frame(height: s(30), alignment: .bottom)
        } else if size == .large, !stats.isEmpty || trend != nil {
            VStack(alignment: .leading, spacing: s(10)) {
                Rectangle().fill(ink.rule).frame(height: s(1))
                if !stats.isEmpty { HStack(alignment: .top, spacing: s(10)) { ForEach(stats.prefix(4)) { stat($0).frame(maxWidth: .infinity, alignment: .leading) } } }
                if drawn {
                    VStack(spacing: s(4)) {
                        TokenBars(days: days, color: color, track: ink.track, spacing: s(7)).frame(minHeight: s(20), maxHeight: s(60))
                        HStack { Text(t.date(days[0].date, "MM/dd")); Spacer(); Text(t("Today")) }.font(sans(9)).foregroundStyle(ink.muted)
                    }
                } else if let trend {
                    let window = source.windows.first { $0.id == trend.meterID }
                    curve(trend, title: t("Trend") + " · " + (window.map(name) ?? t(source.headlineLabel)), top: window == nil ? trend.values.max() ?? 1 : 100)
                }
            }
        }
    }
    /// The quota's own course, for services that do not tell what was used.
    private func curve(_ trend: QuotaTrend, title: String, top: Double) -> some View {
        VStack(alignment: .leading, spacing: s(4)) {
            Text(title).font(sans(11)).foregroundStyle(ink.muted).lineLimit(1)
            GeometryReader { area in
                Path { path in
                    for (index, value) in trend.values.enumerated() {
                        let point = CGPoint(x: area.size.width * Double(index) / Double(trend.values.count - 1), y: area.size.height * (1 - min(1, max(0, value / max(top, 0.01)))))
                        if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                }.stroke(ink.muted, style: StrokeStyle(lineWidth: s(1.5), lineCap: .round, lineJoin: .round))
            }.frame(minHeight: s(20), maxHeight: s(60)).padding(.top, s(2))
            HStack { Text(clock(trend.start)); Spacer(); Text(clock(trend.end)) }.font(sans(9)).monospacedDigit().foregroundStyle(ink.muted)
        }
    }
}

/// Mark, service and nickname on one line.
struct SourceName: View {
    let source: SourcePresentation
    /// Of the service's name, already scaled.
    let size: CGFloat
    let language: AppLanguage
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: size * 0.36) {
            ServiceMark(familyID: source.familyID, size: size * 0.82).alignmentGuide(.firstTextBaseline) { $0[.bottom] - size * 0.06 }
            Group {
                if let nickname = source.nickname { Text("\(Text(source.title)) \(Text(nickname).font(.system(size: size * 0.8, design: .serif)).italic())") }
                else { Text(source.title) }
            }.font(.system(size: size, design: .serif)).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}

/// One bar a day. A day without use keeps its place.
struct TokenBars: View {
    let days: [ServiceTokens.Day]
    let color: Color
    let track: Color
    let spacing: CGFloat
    var body: some View {
        let top = Double(max(1, days.map(\.tokens).max() ?? 1))
        GeometryReader { area in
            HStack(alignment: .bottom, spacing: spacing) {
                ForEach(days.indices, id: \.self) { day in
                    let height = area.size.height * Double(days[day].tokens) / top
                    Group {
                        if height > 0 { RoundedRectangle(cornerRadius: min(spacing * 0.45, height / 2)).fill(color).frame(height: max(spacing * 0.6, height)) }
                        else { Capsule().fill(track).frame(height: spacing * 0.5) }
                    }.frame(maxWidth: .infinity)
                }
            }.frame(width: area.size.width, height: area.size.height, alignment: .bottom)
        }.accessibilityHidden(true)
    }
}
