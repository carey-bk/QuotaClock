import SwiftUI
import QuotaCore

/// The surface shared by the overview and the source pages.
struct OverviewCard<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    var body: some View {
        content().padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(scheme == .dark ? Color.white.opacity(0.045) : Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(contrast == .increased ? 0.35 : scheme == .dark ? 0.10 : 0.08), lineWidth: 1))
            .shadow(color: scheme == .dark ? .clear : .black.opacity(0.03), radius: 3, y: 1)
    }
}
struct CardTitle: View {
    let title: String
    var detail: String?
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
            if let detail { Text(detail).font(.system(size: 10.5)).foregroundStyle(.tertiary) }
        }.lineLimit(1).minimumScaleFactor(0.8)
    }
}
private struct BigFigure: View {
    let value: String
    var body: some View { Text(value).font(.system(size: 28, design: .serif)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText()) }
}
/// The other unit beside a big figure.
private struct SideFigure: View {
    let value: String
    var body: some View { Text(value).font(.system(size: 15, design: .serif)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText()) }
}
/// Settings on the same surface as the figures. A grouped form has margins and a widest size of its own and would not line up.
struct SettingsCard<Content: View>: View {
    let title: String
    var info: String?
    @ViewBuilder let content: () -> Content
    var body: some View {
        OverviewCard {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 5) { CardTitle(title: title); if let info { InfoButton(text: info) } }.padding(.bottom, 8)
                content()
            }.padding(.bottom, -8)
                .font(.system(size: 13)).labeledContentStyle(CardRowStyle()).toggleStyle(CardSwitchStyle())
        }
    }
}
/// One line of a settings card, parted from what stands above it.
struct CardRow<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(spacing: 0) { Divider().opacity(0.7); content().padding(.vertical, 4).frame(maxWidth: .infinity, minHeight: 35, alignment: .leading) }
    }
}
private struct CardRowStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        CardRow { HStack(spacing: 12) { configuration.label.fixedSize(); Spacer(minLength: 0); configuration.content } }
    }
}
private struct CardSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        LabeledContent { Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.switch).controlSize(.mini).labelsHidden() } label: { configuration.label }
    }
}
// MARK: Tokens

private func costNote(_ estimate: CostEstimate?, text: WindowText) -> String {
    guard let estimate, estimate.isIncomplete else { return "" }
    return text("Includes %@ unpriced tokens", text.tokens(estimate.unpricedTokens))
}
private func inlineCostSuffix(_ day: ServiceTokens.Day?, text: WindowText) -> String {
    guard let day, let estimate = day.cost, estimate.usd > 0 else { return "" }
    let coverage = ServiceTokens.costCoverage([day]).map { " (" + text("This Mac only") + " \($0)%)" } ?? ""
    return " · " + text.cost(estimate, compact: true) + coverage
}
/// Says what a cost leaves out when it stands beside tokens of other devices.
private struct CostCoverage: View {
    let days: [ServiceTokens.Day]
    let text: WindowText
    var body: some View {
        if let percent = ServiceTokens.costCoverage(days), CostEstimate.sum(days.compactMap(\.cost)) != nil {
            Text(text("USD covers this Mac only: %d%% of the tokens", percent)).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Everything the first card tells about today.
struct TodayFacts {
    /// Two weeks that end with today.
    var days: [ServiceTokens.Day] = []
    /// The services that were used today.
    var services: [ServiceTokens] = []
    /// What went of each weekly quota since midnight, in percentage points.
    var quotas: [(source: SourcePresentation, used: Double)] = []
    var model: ModelTokens?
    var cacheShare: Double?
    var month: ServiceTokens.Day?
    var today: ServiceTokens.Day? { days.last }
    var yesterday: ServiceTokens.Day? { days.dropLast().last }
    /// Today against the mean of the seven days before it.
    func share(_ unit: UsageUnit) -> Double? {
        let week = days.dropLast().suffix(7).map { $0.value(unit) }, mean = week.reduce(0, +) / Double(max(1, week.count))
        return mean > 0 ? (today?.value(unit) ?? 0) / mean : nil
    }
}

/// How much today came to, who used it, how it compares with the days before, and what it took of the weekly quotas.
struct TodayCard: View {
    let facts: TodayFacts
    /// Every connected service, so that a colour does not depend on who was used today.
    let connected: [String]
    let unit: UsageUnit
    let width: CGFloat
    let text: WindowText
    @State private var pointed: Date?
    @Environment(\.colorScheme) private var scheme
    private var hasCost: Bool { facts.days.contains { $0.cost?.hasValue == true } }

    var body: some View {
        let inner = width - 28
        OverviewCard {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .top, spacing: 24) {
                    total.frame(width: min(230, max(158, inner * 0.27)), alignment: .leading)
                    agents.frame(maxWidth: .infinity)
                    curve.frame(width: min(300, max(128, inner * 0.25)))
                }.fixedSize(horizontal: false, vertical: true)
                if !facts.quotas.isEmpty || facts.model != nil || facts.month != nil {
                    Divider().opacity(0.6)
                    VStack(alignment: .leading, spacing: 7) { quotas; habits }.font(.system(size: 11.5)).lineLimit(1)
                }
            }
        }
    }
    private var total: some View {
        let today = facts.today, figures = text.figures(today?.tokens ?? 0, today?.cost, unit)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                CardTitle(title: text("Today"))
                if hasCost { InfoButton(text: text("API-equivalent USD is estimated from logs on this Mac using public API rates. “+” marks tokens without public pricing. Non-USD services are excluded.")) }
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                BigFigure(value: figures.main).layoutPriority(1)
                if let other = figures.other { SideFigure(value: other).help(costNote(today?.cost, text: text)) }
            }
            CostCoverage(days: facts.days.suffix(1), text: text)
            if let yesterday = facts.yesterday {
                let figures = text.figures(yesterday.tokens, yesterday.cost, unit, compact: true)
                Text(text("Yesterday %@", [figures.main, figures.other].compactMap { $0 }.joined(separator: " · "))).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            }
            if let share = facts.share(unit) {
                Spacer(minLength: 4)
                QuotaBar(remaining: min(100, share * 100), tint: .primary.opacity(0.6), height: 4)
                Text(text("%d%% of the 7-day average", Int((share * 100).rounded()))).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75)
            }
        }
    }
    private var agents: some View {
        let used = facts.services.filter { ($0.days.last?.tokens ?? 0) > 0 }.ranked(by: unit) { $0.days.last?.value($1) ?? 0 }
        let top = max(1e-9, used.first?.days.last?.value(unit) ?? 1)
        return VStack(alignment: .leading, spacing: 9) {
            if used.isEmpty { Text(text("Nothing used yet today")).font(.system(size: 12)).foregroundStyle(.secondary) }
            ForEach(used) { service in
                let day = service.days.last, figures = text.figures(day?.tokens ?? 0, day?.cost, unit, compact: true)
                VStack(spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(service.title).font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 4)
                        Text(figures.main).font(.system(size: 12.5, design: .serif)).monospacedDigit().fixedSize()
                        if hasCost { Text(figures.other ?? "—").font(.system(size: 11.5, design: .serif)).monospacedDigit().foregroundStyle(.secondary).fixedSize().frame(minWidth: 46, alignment: .trailing).help(costNote(day?.cost, text: text)) }
                    }
                    QuotaBar(remaining: 100 * (day?.value(unit) ?? 0) / top, tint: used.count > 1 ? ServiceInk.color(service.id, among: connected, scheme) : ServiceInk.alone, height: 5)
                }.accessibilityElement(children: .combine)
            }
        }.frame(maxHeight: .infinity, alignment: .center)
    }
    /// Drawn by hand: every drawing of a Swift Charts view takes over 200 MB of graphics memory for a moment, and this one is always on show.
    private var curve: some View {
        let days = facts.days, top = max(1e-9, days.map { $0.value(unit) }.max() ?? 1) * 1.08, values = days.map { $0.value(unit) / top }
        let marked = days.firstIndex { $0.date == pointed } ?? days.count - 1
        return VStack(alignment: .trailing, spacing: 4) {
            GeometryReader { area in
                let width = area.size.width - 8, step = width / Double(max(1, days.count - 1))
                ZStack(alignment: .topLeading) {
                    SmoothLine(values: values, filled: true).fill(LinearGradient(colors: [.primary.opacity(0.14), .primary.opacity(0)], startPoint: .top, endPoint: .bottom))
                    SmoothLine(values: values).stroke(Color.primary.opacity(0.75), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    if values.indices.contains(marked) {
                        Circle().fill(Color.primary).frame(width: 6, height: 6).position(x: Double(marked) * step, y: area.size.height * (1 - values[marked]))
                    }
                }
                .frame(width: max(0, width)).padding(.horizontal, 4).contentShape(Rectangle())
                .onContinuousHover { phase in
                    guard case .active(let point) = phase, step > 0, !days.isEmpty else { pointed = nil; return }
                    pointed = days[min(days.count - 1, max(0, Int(((point.x - 4) / step).rounded())))].date
                }
            }.frame(minHeight: 64)
            Group {
                if let day = days.first(where: { $0.date == pointed }) {
                    let figures = text.figures(day.tokens, day.cost, unit, compact: true)
                    Text(text.date(day.date, "MM/dd") + "  " + [figures.main, figures.other].compactMap { $0 }.joined(separator: " · ")).monospacedDigit().foregroundStyle(.secondary)
                } else { Text(text("Last %d days", days.count)).foregroundStyle(.secondary) }
            }.font(.system(size: 10.5)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .accessibilityElement().accessibilityLabel(text("Last %d days", days.count))
        .accessibilityValue(days.map { text.date($0.date, "MM/dd") + " " + text.figures($0.tokens, $0.cost, unit).main }.joined(separator: ", "))
    }
    @ViewBuilder private var quotas: some View {
        if !facts.quotas.isEmpty {
            let mixed = Set(facts.quotas.map(\.source.familyID)).count > 1
            FlowLayout(spacing: 13) {
                Text(text("Weekly quota used")).foregroundStyle(.secondary)
                ForEach(facts.quotas, id: \.source.id) { item in
                    let alone = facts.quotas.filter { $0.source.familyID == item.source.familyID }.count == 1
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        RoundedRectangle(cornerRadius: 2).fill(mixed ? ServiceInk.color(item.source.familyID, among: connected, scheme) : ServiceInk.alone).frame(width: 7, height: 7)
                        Text(alone ? item.source.title : item.source.nickname ?? item.source.title)
                        Text(QuotaFormat.percentage(item.used)).font(.system(size: 12, design: .serif)).monospacedDigit()
                    }.fixedSize().accessibilityElement(children: .combine)
                }
            }
        }
    }
    private var habits: some View {
        FlowLayout(spacing: 20) {
            if let model = facts.model { fact(text("Most used"), model.name) }
            if let share = facts.cacheShare { fact(text("Read from cache"), QuotaFormat.percentage(share)) }
            if let month = facts.month {
                let figures = text.figures(month.tokens, month.cost, unit, compact: true)
                fact(text("This month"), [figures.main, figures.other].compactMap { $0 }.joined(separator: " · "))
            }
        }
    }
    private func fact(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title).foregroundStyle(.secondary)
            Text(value).font(.system(size: 12, design: .serif)).monospacedDigit()
        }.fixedSize().accessibilityElement(children: .combine)
    }
}
/// A smooth line through evenly spaced values between 0 and 1. It levels out at every peak and dip, so it never swings past a value.
private struct SmoothLine: Shape {
    let values: [Double]
    var filled = false
    func path(in rect: CGRect) -> Path {
        guard values.count > 1 else { return Path() }
        let step = rect.width / Double(values.count - 1)
        let points = values.indices.map { CGPoint(x: rect.minX + Double($0) * step, y: rect.maxY - values[$0] * rect.height) }
        let rises = zip(points.dropFirst(), points).map { $0.y - $1.y }
        let slants = points.indices.map { index -> Double in
            guard index > 0, index < rises.count else { return index == 0 ? rises[0] : rises[index - 1] }
            let (before, after) = (rises[index - 1], rises[index])
            return before * after <= 0 ? 0 : 2 * before * after / (before + after)
        }
        var path = Path()
        path.move(to: points[0])
        for index in rises.indices {
            path.addCurve(to: points[index + 1], control1: CGPoint(x: points[index].x + step / 3, y: points[index].y + slants[index] / 3),
                          control2: CGPoint(x: points[index + 1].x - step / 3, y: points[index + 1].y - slants[index + 1] / 3))
        }
        if filled { path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY)); path.closeSubpath() }
        return path
    }
}

/// The week as stacked days, with the apps behind it from most to least. The list is also the legend.
struct WeekCard: View {
    let services: [ServiceTokens]
    /// Every connected service, so that a colour does not depend on who is in the chart.
    let connected: [String]
    let unit: UsageUnit
    let text: WindowText
    @State private var pointed: Int?
    @Environment(\.colorScheme) private var scheme
    private func shown(_ service: ServiceTokens) -> [ServiceTokens.Day] { pointed.map { [service.days[$0]] } ?? service.days }
    private func rowNote(_ service: ServiceTokens) -> String {
        let days = shown(service)
        return [ServiceTokens.costCoverage(days).map { text("USD covers this Mac only: %d%% of the tokens", $0) } ?? "", costNote(ServiceTokens.sum(days)?.cost, text: text)].filter { !$0.isEmpty }.joined(separator: "\n")
    }
    private func color(_ service: ServiceTokens) -> Color { services.count > 1 ? ServiceInk.color(service.id, among: connected, scheme) : ServiceInk.alone }
    var body: some View {
        let hasCost = services.contains { $0.cost?.hasValue == true }, sum = ServiceTokens.sum(services.flatMap { shown($0) })
        let figures = text.figures(sum?.tokens ?? 0, sum?.cost, unit)
        OverviewCard {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    CardTitle(title: pointed.flatMap { day in services.first.map { text.date($0.days[day].date, "MM/dd") } } ?? text("Last %d days", 7))
                    if pointed == nil {
                        InfoButton(text: text("Today is included. Codex counts each account with all its devices. Claude and Antigravity count what was used on this Mac.")
                                   + (hasCost ? "\n\n" + text("API-equivalent USD is estimated from logs on this Mac using public API rates. “+” marks tokens without public pricing. Non-USD services are excluded.") : ""))
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    BigFigure(value: figures.main).layoutPriority(1)
                    if let other = figures.other { SideFigure(value: other).help(costNote(sum?.cost, text: text)) }
                }
                CostCoverage(days: services.flatMap { shown($0) }, text: text)
                bars.frame(minHeight: 64).padding(.vertical, 4)
                VStack(spacing: 4) {
                    ForEach(services) { service in
                        let day = ServiceTokens.sum(shown(service)), figures = text.figures(day?.tokens ?? 0, day?.cost, unit, compact: true)
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 2).fill(color(service)).frame(width: 8, height: 8).accessibilityHidden(true)
                            Text(service.title).font(.system(size: 11.5)).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer(minLength: 4)
                            Text(figures.main).font(.system(size: 12, design: .serif)).monospacedDigit().fixedSize()
                            if hasCost {
                                Text(figures.other ?? "—").font(.system(size: 11.5, design: .serif)).monospacedDigit().foregroundStyle(.secondary).fixedSize()
                                    .frame(minWidth: 48, alignment: .trailing).help(rowNote(service))
                            }
                        }.accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
    private var bars: some View {
        let count = services.first?.days.count ?? 0
        let totals = (0..<count).map { day in services.reduce(0) { $0 + $1.days[day].value(unit) } }, top = max(1e-9, totals.max() ?? 1)
        return GeometryReader { area in
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(0..<count, id: \.self) { day in
                    VStack(spacing: 1) {
                        Spacer(minLength: 0)
                        // The largest service stands at the bottom, where days compare best.
                        ForEach(services.reversed()) { service in
                            let height = area.size.height * service.days[day].value(unit) / top
                            if height > 0 { RoundedRectangle(cornerRadius: min(2, height / 2)).fill(color(service)).frame(height: max(1, height - 1)) }
                        }
                        if totals[day] == 0 { Capsule().fill(Color.primary.opacity(0.12)).frame(height: 2) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).opacity(pointed == nil || pointed == day ? 1 : 0.4)
                    .contentShape(Rectangle()).onHover { if $0 { pointed = day } else if pointed == day { pointed = nil } }
                }
            }
        }.accessibilityHidden(true)
    }
}

/// One source's figures over a bar for each of the last thirty days.
struct SourceUsageCard: View {
    struct Stat: Identifiable { let title: String, value: String; var note: String?; var id: String { title } }
    let days: [ServiceTokens.Day]
    let stats: [Stat]
    var quotaWeek: QuotaWindowCost? = nil
    var quotaWeekLocalOnlyBadge = false
    let info: String?
    let text: WindowText
    @State private var pointed: Int?
    var body: some View {
        OverviewCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 5) { CardTitle(title: text("Activity")); if let info { InfoButton(text: info) } }
                if let quotaWeek {
                    quotaWeekSection(quotaWeek)
                    if !stats.isEmpty { Divider().opacity(0.6) }
                }
                if !stats.isEmpty {
                    let columns = Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: stats.count > 5 ? 4 : stats.count)
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                        ForEach(stats) { stat in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(stat.title).font(.system(size: 11)).foregroundStyle(.secondary).frame(height: 14) // A shortened title must not lift its figure.
                                Text(stat.value).font(.system(size: 19, design: .serif)).monospacedDigit()
                                if let note = stat.note { Text(note).font(.system(size: 10)).monospacedDigit().foregroundStyle(.secondary) }
                            }.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                        }
                    }
                }
                if days.contains(where: { $0.tokens > 0 }) {
                    Spacer(minLength: 0)
                    VStack(spacing: 5) {
                        bars.frame(height: 72)
                        HStack {
                            if let pointed {
                                let hovered = days[pointed]
                                Text(text.date(hovered.date, "MM/dd") + "  " + text.tokens(hovered.tokens) + inlineCostSuffix(hovered, text: text)).monospacedDigit().foregroundStyle(.secondary)
                            }
                            else { Text(text.date(days[0].date, "MM/dd")).foregroundStyle(.tertiary) }
                            Spacer()
                            Text(text("Today")).foregroundStyle(.tertiary)
                        }.font(.system(size: 10))
                    }
                }
            }
        }
    }
    private func quotaWeekSection(_ quotaWeek: QuotaWindowCost) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(text("This quota week")).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).fixedSize()
                Text(text.date(quotaWeek.start, "MM/dd HH:mm") + "–" + text.date(quotaWeek.end, "MM/dd HH:mm"))
                    .font(.system(size: 10)).monospacedDigit().foregroundStyle(.tertiary).lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 4)
                if quotaWeekLocalOnlyBadge {
                    Text(text("This Mac only")).font(.system(size: 10)).foregroundStyle(.tertiary).fixedSize()
                }
            }
            if quotaWeek.isAmbiguous {
                Text(text("Multiple accounts share this reset time.")).font(.system(size: 10.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(text.cost(quotaWeek.cost, approx: quotaWeek.cost.usd > 0))
                        .font(.system(size: 25, design: .serif)).monospacedDigit()
                        .contentTransition(.numericText())
                    if quotaWeek.tokens > 0 {
                        Text(text.tokens(quotaWeek.tokens))
                            .font(.system(size: 13.5, design: .serif)).monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }.lineLimit(1).minimumScaleFactor(0.75)
                if quotaWeek.cost.isIncomplete {
                    Text(text("Includes %@ unpriced tokens", text.tokens(quotaWeek.cost.unpricedTokens)))
                        .font(.system(size: 10.5)).foregroundStyle(.secondary)
                }
            }
        }.accessibilityElement(children: .combine)
    }
    private var bars: some View {
        let top = Double(max(1, days.map(\.tokens).max() ?? 1))
        return GeometryReader { area in
            HStack(alignment: .bottom, spacing: area.size.width > 480 ? 5 : 3) {
                ForEach(days.indices, id: \.self) { day in
                    let height = area.size.height * Double(days[day].tokens) / top
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        if height > 0 { RoundedRectangle(cornerRadius: min(2.5, height / 2)).fill(ServiceInk.alone).frame(maxWidth: 22).frame(height: max(2, height)) }
                        else { Capsule().fill(Color.primary.opacity(0.12)).frame(maxWidth: 22).frame(height: 2) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).opacity(pointed == nil || pointed == day ? 1 : 0.4)
                    .contentShape(Rectangle()).onHover { if $0 { pointed = day } else if pointed == day { pointed = nil } }
                }
            }
        }
        .accessibilityElement().accessibilityLabel(text("Last %d days", days.count))
        .accessibilityValue(days.filter { $0.tokens > 0 }.map { text.date($0.date, "MM/dd") + " " + text.tokens($0.tokens) }.joined(separator: ", "))
    }
}

// MARK: Habits

/// One square a day, darker the more was used that day. The squares grow and shrink with the period and the window.
struct ActivityCard: View {
    @Environment(\.colorScheme) private var scheme
    let activity: TokenActivity
    let services: [String]
    let unit: UsageUnit
    let width: CGFloat
    let now: Date
    let text: WindowText
    @AppStorage("overview.activityRange") private var range = ActivityRange.half
    /// Read by the caption and the frame alone, so that moving the pointer draws no square again.
    @MainActor @Observable final class Pointer {
        var place: (column: Int, row: Int)?
        var cell: ActivityGrid.Cell?
    }
    @State private var pointer = Pointer()
    /// The tallest this card has been at its width. The page keeps that height, so that choosing a shorter range does not pull the choices away from the pointer.
    @State private var tallest = CGSize.zero
    private static let aside: CGFloat = 150

    /// Squares as large as the width allows, up to a size that keeps the card low.
    private struct Size: Equatable { let cell: CGFloat, gap: CGFloat, width: CGFloat, height: CGFloat
        init(_ columns: Int, _ rows: Int, width: CGFloat, most: CGFloat) {
            let free = width / CGFloat(max(1, columns)); gap = min(6, max(2, free * 0.16))
            cell = min(most, max(4, (width - gap * CGFloat(columns - 1)) / CGFloat(max(1, columns))))
            self.width = cell * CGFloat(columns) + gap * CGFloat(columns - 1); height = cell * CGFloat(rows) + gap * CGFloat(rows - 1)
        }
    }
    var body: some View {
        let inner = width - 28, most: CGFloat = switch range { case .month: 46; case .half: 24; case .year: 17 }
        // One long row where thirty days still make squares of a good size.
        let grid = ActivityGrid(activity.totals(last: range.days, of: services, now: now), range: range, unit: unit, since: activity.firstDay(of: services), rows: inner >= 1_080 ? 1 : 2)
        let size = Size(grid.columns.count, grid.rows, width: inner, most: most), beside = inner - size.width >= Self.aside + 20
        OverviewCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    CardTitle(title: text("Daily activity"))
                    Spacer(minLength: 0)
                    Caption(pointer: pointer, unit: unit, text: text)
                    ChoicePills(choices: [(.month, text("30 days")), (.half, text("Half a year")), (.year, text("1 year"))], selection: $range)
                }
                HStack(alignment: .top, spacing: 20) {
                    VStack(alignment: .leading, spacing: 5) {
                        squares(grid, size)
                        if !grid.months.isEmpty {
                            ZStack(alignment: .topLeading) {
                                Color.clear.frame(height: 12)
                                ForEach(grid.months, id: \.column) { month in
                                    Text(text.date(month.date, "LLL")).font(.system(size: 10)).foregroundStyle(.secondary).fixedSize().offset(x: CGFloat(month.column) * (size.cell + size.gap))
                                }
                            }.frame(width: size.width, alignment: .leading)
                        }
                    }
                    if beside { VStack(alignment: .leading, spacing: 9) { summary(grid, stacked: true) }.frame(maxWidth: .infinity, alignment: .leading) }
                }
                if !beside { FlowLayout(spacing: 18) { summary(grid, stacked: false) }.padding(.top, range == .month ? 2 : 0) }
            }
        }
        .accessibilityElement(children: .combine)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            tallest = CGSize(width: size.width, height: size.width == tallest.width ? max(size.height, tallest.height) : size.height)
        }
        .frame(minHeight: tallest.width == width ? tallest.height : 0, alignment: .top)
    }
    /// One drawing however many squares there are. Only the frame of the pointed one is a view of its own.
    private func squares(_ grid: ActivityGrid, _ size: Size) -> some View {
        let step = size.cell + size.gap, levels: [Double] = [0.06, 0.22, 0.42, 0.64, 0.90], radius = min(7, size.cell * 0.22)
        return Squares(grid: grid, size: size, levels: levels, radius: radius, text: text, scheme: scheme).equatable()
        .frame(width: size.width, height: size.height).contentShape(Rectangle())
        .onContinuousHover { phase in
            guard case .active(let point) = phase, step > 0 else { pointer.cell = nil; return }
            let column = Int(point.x / step), row = Int(point.y / step)
            let cell = point.x >= 0 && point.y >= 0 && grid.columns.indices.contains(column) && grid.columns[column].indices.contains(row) ? grid.columns[column][row] : nil
            if cell != pointer.cell { pointer.place = (column, row); pointer.cell = cell }
        }
        .overlay(alignment: .topLeading) { Outline(pointer: pointer, cell: size.cell, step: step, radius: radius) }
    }
    /// Drawn again only when the squares change, as a few plain shapes: see `Sketch`.
    private struct Squares: View, Equatable {
        let grid: ActivityGrid, size: Size, levels: [Double], radius: CGFloat, text: WindowText, scheme: ColorScheme
        var body: some View { SketchView(sketch: sketch) }
        private var sketch: Sketch {
            let step = size.cell + size.gap, sketch = Sketch(size: CGSize(width: size.width, height: size.height)), pen = sketch.pen
            var filled = [Path](repeating: Path(), count: levels.count), empty = Path()
            for (column, cells) in grid.columns.enumerated() {
                for (row, cell) in cells.enumerated() {
                    guard let cell else { continue }
                    let square = CGRect(x: CGFloat(column) * step, y: CGFloat(row) * step, width: size.cell, height: size.cell)
                    if cell.isRecorded { filled[cell.level].addPath(Path(roundedRect: square, cornerRadius: radius)) }
                    else { empty.addPath(Path(roundedRect: square.insetBy(dx: 0.5, dy: 0.5), cornerRadius: radius)) }
                }
            }
            for (level, path) in filled.enumerated() { pen.fill(path, .primary.opacity(levels[level])) }
            pen.stroke(empty, .primary.opacity(0.13), lineWidth: 1)
            guard grid.months.isEmpty, size.cell >= 22 else { return sketch }
            for (column, cells) in grid.columns.enumerated() {
                for (row, cell) in cells.enumerated() {
                    guard let cell else { continue }
                    let ink: Color = cell.level > 2 ? Color(nsColor: .windowBackgroundColor) : .primary
                    pen.draw(Text(text.date(cell.date, "d")).font(.system(size: min(13, size.cell * 0.32), design: .serif)).foregroundStyle(ink.opacity(cell.isRecorded ? 1 : 0.5)),
                             at: CGPoint(x: CGFloat(column) * step + size.cell / 2, y: CGFloat(row) * step + size.cell / 2))
                }
            }
            return sketch
        }
    }
    private struct Caption: View {
        let pointer: Pointer, unit: UsageUnit, text: WindowText
        var body: some View {
            if let cell = pointer.cell {
                let figures = text.figures(cell.day.tokens, cell.day.cost, unit, compact: true)
                Text(text.date(cell.date, "MM/dd") + "  " + (cell.isRecorded ? [figures.main, figures.other].compactMap { $0 }.joined(separator: " · ") : text("No records yet")))
                    .font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }
    private struct Outline: View {
        let pointer: Pointer, cell: CGFloat, step: CGFloat, radius: CGFloat
        var body: some View {
            if pointer.cell != nil, let place = pointer.place {
                RoundedRectangle(cornerRadius: radius).strokeBorder(Color.primary, lineWidth: 1.25).frame(width: cell, height: cell)
                    .offset(x: CGFloat(place.column) * step, y: CGFloat(place.row) * step).allowsHitTesting(false)
            }
        }
    }
    @ViewBuilder private func summary(_ grid: ActivityGrid, stacked: Bool) -> some View {
        let facts = grid.summary(unit), sum = ServiceTokens.sum(grid.cells.map(\.day)), figures = text.figures(sum?.tokens ?? 0, sum?.cost, unit, compact: true)
        fact(text("Days used"), text("%d of %d", facts.active, grid.cells.filter(\.isRecorded).count), stacked)
        fact(text("Longest streak"), text("%d days", facts.streak), stacked)
        if let day = facts.busiest { fact(text("Busiest day"), text.date(day.date, "MM/dd") + " · " + text.figures(day.tokens, day.cost, unit, compact: true).main, stacked) }
        fact(text("Total"), [figures.main, figures.other].compactMap { $0 }.joined(separator: " · "), stacked)
        if let first = grid.cells.first(where: { !$0.isRecorded }).flatMap({ _ in grid.cells.first(where: \.isRecorded) }) { fact(text("Recorded since"), text.date(first.date, "yyyy/MM/dd"), stacked) }
    }
    private func fact(_ title: String, _ value: String, _ stacked: Bool) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 1)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 5))
        return layout {
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 12, design: .serif)).monospacedDigit()
        }.lineLimit(1).fixedSize()
    }
}

/// The models behind the tokens, for the period one picks.
struct ModelsCard: View {
    let activity: TokenActivity
    let services: [String]
    let connected: [String]
    let now: Date
    var unit = UsageUnit.tokens
    let text: WindowText
    @AppStorage("overview.modelDays") private var days = 7
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let models = Array(activity.models(last: days, of: services, now: now).ranked(by: unit) { $0.value($1) }.prefix(5))
        let top = max(1e-9, models.first?.value(unit) ?? 1), mixed = Set(models.map(\.makerID)).count > 1
        let anyCost = models.contains { ($0.cost?.usd ?? 0) > 0 }
        let infoText = text("Counted from the logs on this Mac. Use on other devices does not name its models.")
            + (anyCost ? "\n\n" + text("API-equivalent USD is estimated using public API rates. “+” marks tokens without public pricing.") : "")
        OverviewCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    HStack(spacing: 5) {
                        CardTitle(title: text("Top models"))
                        InfoButton(text: infoText)
                    }
                    Spacer(minLength: 4)
                    ChoicePills(choices: [(1, text("Today")), (7, text("%d days", 7)), (30, text("%d days", 30))], selection: $days)
                }
                if models.isEmpty { Text(text("No records yet")).font(.system(size: 12)).foregroundStyle(.secondary) }
                VStack(spacing: 8) {
                    ForEach(models) { model in
                        VStack(spacing: 4) {
                            HStack(spacing: 6) {
                                mark(model).frame(width: 14)
                                Text(model.name).font(.system(size: 12)).lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 4)
                                let figures = text.figures(model.tokens, model.cost, unit, compact: true)
                                Text(figures.main).font(.system(size: 12, design: .serif)).monospacedDigit().foregroundStyle(anyCost ? .primary : .secondary).fixedSize()
                                if anyCost {
                                    Text(figures.other ?? "—").font(.system(size: 11.5, design: .serif)).monospacedDigit().foregroundStyle(.secondary).fixedSize()
                                        .frame(minWidth: 48, alignment: .trailing).help(costNote(model.cost, text: text))
                                }
                            }
                            QuotaBar(remaining: 100 * model.value(unit) / top, tint: mixed ? ServiceInk.color(model.makerID ?? "", among: connected, scheme) : ServiceInk.alone, height: 3)
                        }.accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
    @ViewBuilder private func mark(_ model: ModelTokens) -> some View {
        if model.makerID == "gemini" { Image(systemName: "sparkle").font(.system(size: 12)).accessibilityHidden(true) } else { ServiceMark(familyID: model.makerID ?? "", size: 13) }
    }
}
