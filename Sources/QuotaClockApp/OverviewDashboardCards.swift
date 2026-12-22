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

/// Everything the first card tells about a range.
struct UsageFacts {
    var range = UsageRange.today
    /// Ends with today and reaches back far enough to compare.
    var days: [ServiceTokens.Day] = []
    /// The services that were used in the range, largest first.
    var services: [ServiceTokens] = []
    /// What went of each weekly quota since midnight, in percentage points.
    var quotas: [(source: SourcePresentation, used: Double)] = []
    var cacheShare: Double?
    /// The first day of any record.
    var first: Date?
    var current: ArraySlice<ServiceTokens.Day> { days.suffix(range.rawValue) }
    /// Yesterday, or as many days as the range has before it.
    var before: ServiceTokens.Day? { ServiceTokens.sum(Array(days.dropLast(range.rawValue).suffix(range.rawValue))) }
}

/// How much was used today or lately, by whom, and how that compares with the time before.
/// Every range takes the same room, so that choosing another one moves nothing on the page.
struct UsageCard: View {
    let facts: UsageFacts
    @Binding var range: UsageRange
    /// Every connected service, so that a colour does not depend on who was used.
    let connected: [String]
    let unit: UsageUnit
    let width: CGFloat
    let text: WindowText
    @State private var pointed: Date?
    @Environment(\.colorScheme) private var scheme
    private static let height: CGFloat = 106
    private var hasCost: Bool { facts.days.contains { $0.cost?.hasValue == true } }
    /// The day under the pointer, where every day has a column of its own.
    private var column: Int? { facts.range == .today ? nil : pointed.flatMap { date in facts.current.firstIndex { $0.date == date }.map { $0 - facts.current.startIndex } } }

    var body: some View {
        let inner = width - 28, side = min(230, max(158, inner * 0.27))
        OverviewCard {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 5) {
                    CardTitle(title: column.map { text.date(facts.current[facts.current.startIndex + $0].date, "MM/dd") } ?? text("Usage"))
                    InfoButton(text: text("Today is included. Codex counts each account with all its devices. Claude and Antigravity count what was used on this Mac.")
                               + (hasCost ? "\n\n" + text("API-equivalent USD is estimated from logs on this Mac using public API rates. “+” marks tokens without public pricing. Non-USD services are excluded.") : ""))
                    Spacer(minLength: 8)
                    ChoicePills(choices: [(.today, text("Today")), (.week, text("%d days", 7)), (.month, text("%d days", 30))], selection: $range)
                }
                HStack(alignment: .top, spacing: 24) {
                    total.frame(width: side, alignment: .leading)
                    if facts.range == .today {
                        agents.frame(maxWidth: .infinity)
                        curve.frame(width: min(300, max(128, inner * 0.25)))
                    } else {
                        columns.frame(maxWidth: .infinity)
                        legend(roomy: inner * 0.28 >= 172).frame(width: min(240, max(150, inner * 0.28)))
                    }
                }.frame(height: Self.height)
                Divider().opacity(0.6)
                footer.font(.system(size: 11.5)).lineLimit(1).frame(maxWidth: .infinity, minHeight: 16, maxHeight: 16, alignment: .leading)
            }
        }.onChange(of: range) { _, _ in pointed = nil }
        #if ONBOARDING_PREVIEW
        .onReceive(NotificationCenter.default.publisher(for: CyclesCard.rest)) { note in
            guard let place = note.object as? [String], place.first == "usage", let ago = place.last.flatMap({ Int($0) }) else { return }
            pointed = facts.current.dropLast(ago).last?.date
        }
        #endif
    }
    private var total: some View {
        let shown = column.map { [facts.current[facts.current.startIndex + $0]] } ?? Array(facts.current)
        let sum = ServiceTokens.sum(shown), figures = text.figures(sum?.tokens ?? 0, sum?.cost, unit), share = facts.range.share(facts.days, unit, since: facts.first)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                BigFigure(value: figures.main).layoutPriority(1)
                if let other = figures.other { SideFigure(value: other).help(costNote(sum?.cost, text: text)) }
            }
            CostCoverage(days: shown, text: text)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 4) {
                if let before = facts.before, facts.range == .today || share != nil {
                    let figures = text.figures(before.tokens, before.cost, unit, compact: true), said = [figures.main, figures.other].compactMap { $0 }.joined(separator: " · ")
                    note(facts.range == .today ? text("Yesterday %@", said) : text("Previous %1$d days %2$@", facts.range.rawValue, said))
                }
                if let share {
                    let percent = Int((share * 100).rounded())
                    QuotaBar(remaining: min(100, share * 100), tint: .primary.opacity(0.6), height: 4)
                    note(facts.range == .today ? text("%d%% of the 7-day average", percent) : text("%1$d%% of the previous %2$d days", percent, facts.range.rawValue))
                }
            }.opacity(column == nil ? 1 : 0) // Speaks of the whole range.
        }.frame(maxHeight: .infinity, alignment: .topLeading)
    }
    private func note(_ said: String) -> some View { Text(said).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.75) }
    private func ink(_ service: ServiceTokens) -> Color { facts.services.count > 1 ? ServiceInk.color(service.id, among: connected, scheme) : ServiceInk.alone }

    // MARK: Today

    private var agents: some View {
        let used = facts.services, top = max(1e-9, used.first?.value(unit) ?? 1), tight = used.count > 3
        return VStack(alignment: .leading, spacing: tight ? 5 : 9) {
            if used.isEmpty { Text(text("Nothing used yet today")).font(.system(size: 12)).foregroundStyle(.secondary) }
            ForEach(used) { service in
                let figures = text.figures(service.total, service.cost, unit, compact: true)
                VStack(spacing: tight ? 2 : 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(service.title).font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 4)
                        Text(figures.main).font(.system(size: 12.5, design: .serif)).monospacedDigit().fixedSize()
                        if hasCost { Text(figures.other ?? "—").font(.system(size: 11.5, design: .serif)).monospacedDigit().foregroundStyle(.secondary).fixedSize().frame(minWidth: 46, alignment: .trailing).help(costNote(service.cost, text: text)) }
                    }
                    QuotaBar(remaining: 100 * service.value(unit) / top, tint: ink(service), height: tight ? 4 : 5)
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
        .accessibilityElement().accessibilityLabel(text("Last %d days", days.count)).accessibilityValue(spoken(days[...]))
    }

    // MARK: Several days

    /// A column for every day, its services one on the other.
    private var columns: some View {
        let days = Array(facts.current), services = facts.services, few = days.count <= 7, gap: CGFloat = few ? 6 : 2
        let totals = days.indices.map { day in services.reduce(0) { $0 + $1.days[day].value(unit) } }, top = max(1e-9, totals.max() ?? 1)
        return VStack(spacing: 4) {
            GeometryReader { area in
                HStack(alignment: .bottom, spacing: gap) {
                    ForEach(days.indices, id: \.self) { day in
                        VStack(spacing: 1) {
                            Spacer(minLength: 0)
                            // The largest service stands at the bottom, where days compare best.
                            ForEach(services.reversed()) { service in
                                let height = area.size.height * service.days[day].value(unit) / top
                                if height > 0 { RoundedRectangle(cornerRadius: min(2, height / 2)).fill(ink(service)).frame(height: max(1, height - 1)) }
                            }
                            if totals[day] == 0 { Capsule().fill(Color.primary.opacity(0.12)).frame(height: 2) }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity).opacity(column == nil || column == day ? 1 : 0.4)
                    }
                }.contentShape(Rectangle())
                .onContinuousHover { phase in
                    guard case .active(let point) = phase, !days.isEmpty else { pointed = nil; return }
                    let next = days[min(days.count - 1, max(0, Int(point.x / area.size.width * CGFloat(days.count))))].date
                    if next != pointed { pointed = next }
                }
            }
            Group {
                if few { HStack(spacing: gap) { ForEach(days, id: \.date) { day in Text(day.date == days.last?.date ? text("Today") : text.date(day.date, "EEE")).frame(maxWidth: .infinity) } } }
                else { HStack { Text(days.first.map { text.date($0.date, "MM/dd") } ?? ""); Spacer(); Text(text("Today")) } }
            }.font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7).frame(height: 13)
        }
        .accessibilityElement().accessibilityLabel(text("Last %d days", days.count)).accessibilityValue(spoken(days[...]))
    }
    private func legend(roomy: Bool) -> some View {
        VStack(spacing: 7) {
            if facts.services.isEmpty { Text(text("No records yet")).font(.system(size: 12)).foregroundStyle(.secondary) }
            ForEach(facts.services) { service in
                let days = column.map { [service.days[$0]] } ?? service.days, sum = ServiceTokens.sum(days), figures = text.figures(sum?.tokens ?? 0, sum?.cost, unit, compact: true)
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2).fill(ink(service)).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(service.title).font(.system(size: 11.5)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Text(figures.main).font(.system(size: 12, design: .serif)).monospacedDigit().fixedSize()
                    if hasCost, roomy { Text(figures.other ?? "—").font(.system(size: 11.5, design: .serif)).monospacedDigit().foregroundStyle(.secondary).fixedSize().frame(minWidth: 46, alignment: .trailing) }
                }.help(rowNote(days)).accessibilityElement(children: .combine)
            }
        }.frame(maxHeight: .infinity, alignment: .center)
    }
    private func rowNote(_ days: [ServiceTokens.Day]) -> String {
        [ServiceTokens.costCoverage(days).map { text("USD covers this Mac only: %d%% of the tokens", $0) } ?? "", costNote(ServiceTokens.sum(days)?.cost, text: text)].filter { !$0.isEmpty }.joined(separator: "\n")
    }
    private func spoken(_ days: ArraySlice<ServiceTokens.Day>) -> String { days.map { text.date($0.date, "MM/dd") + " " + text.figures($0.tokens, $0.cost, unit).main }.joined(separator: ", ") }

    // MARK: One line below

    @ViewBuilder private var footer: some View {
        let cached = facts.cacheShare.map { (text("Read from cache"), QuotaFormat.percentage($0)) }
        if facts.range == .today, !facts.quotas.isEmpty {
            HStack(spacing: 20) { quotas; if let cached { fact(cached.0, cached.1) } }
        } else {
            let mean = UsageRange.mean(Array(facts.range == .today ? facts.days[...] : facts.current), since: facts.first).map { (text("Daily average"), said($0)) }
            let top = facts.range == .today ? nil : facts.current.filter { $0.value(unit) > 0 }.max { $0.value(unit) < $1.value(unit) }
            let busiest = top.map { (text("Busiest day"), text.date($0.date, "MM/dd") + " · " + text.figures($0.tokens, $0.cost, unit, compact: true).main) }
            let all = [mean, busiest, cached].compactMap { $0 }
            // The last ones give way where the line is short. It must never widen the page.
            ViewThatFits(in: .horizontal) {
                ForEach((0...all.count).reversed(), id: \.self) { count in HStack(spacing: 20) { ForEach(all.prefix(count), id: \.0) { fact($0.0, $0.1) } } }
            }
        }
    }
    private func said(_ day: ServiceTokens.Day) -> String {
        let figures = text.figures(day.tokens, day.cost, unit, compact: true)
        return [figures.main, figures.other].compactMap { $0 }.joined(separator: " · ")
    }
    /// As many as fit on the line. The others are named on hover.
    private var quotas: some View {
        let all = facts.quotas, mixed = Set(all.map(\.source.familyID)).count > 1
        return ViewThatFits(in: .horizontal) {
            ForEach((1...max(1, all.count)).reversed(), id: \.self) { count in
                HStack(spacing: 13) {
                    Text(text("Weekly quota used")).foregroundStyle(.secondary)
                    ForEach(all.prefix(count), id: \.source.id) { item in
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            RoundedRectangle(cornerRadius: 2).fill(mixed ? ServiceInk.color(item.source.familyID, among: connected, scheme) : ServiceInk.alone).frame(width: 7, height: 7)
                            Text(name(item.source))
                            Text(QuotaFormat.percentage(item.used)).font(.system(size: 12, design: .serif)).monospacedDigit()
                        }.accessibilityElement(children: .combine)
                    }
                    if count < all.count {
                        Text("+\(all.count - count)").foregroundStyle(.secondary)
                            .help(all.dropFirst(count).map { name($0.source) + " " + QuotaFormat.percentage($0.used) }.joined(separator: "\n"))
                    }
                }.fixedSize()
            }
        }
    }
    private func name(_ source: SourcePresentation) -> String { facts.quotas.filter { $0.source.familyID == source.familyID }.count == 1 ? source.title : source.nickname ?? source.title }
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

/// One square a day, darker the more was used that day. All ranges fill the same area, only the size of the squares changes.
struct ActivityCard: View {
    @Environment(\.colorScheme) private var scheme
    let activity: TokenActivity
    let services: [String]
    let unit: UsageUnit
    let width: CGFloat
    let now: Date
    let text: WindowText
    @AppStorage("overview.activityRange") private var range = ActivityRange.half
    /// Read by the heading and the frame alone, so that moving the pointer draws no square again.
    @MainActor @Observable final class Pointer {
        var place: (column: Int, row: Int)?
        var cell: ActivityGrid.Cell?
    }
    @State private var pointer = Pointer()

    private struct Size: Equatable { let step: CGSize, cell: CGSize, area: CGSize, radius: CGFloat
        init(_ fit: ActivityFit, area: CGSize) {
            let gap = max(1.5, min(fit.stepX, fit.stepY) * ActivityFit.gap)
            step = CGSize(width: (area.width + gap) / CGFloat(fit.columns), height: (area.height + gap) / CGFloat(fit.rows))
            cell = CGSize(width: step.width - gap, height: step.height - gap); self.area = area; radius = min(6, min(cell.width, cell.height) * 0.22)
        }
        func origin(_ column: Int, _ row: Int) -> CGPoint { CGPoint(x: CGFloat(column) * step.width, y: CGFloat(row) * step.height) }
    }
    var body: some View {
        let inner = width - 28, area = CGSize(width: inner, height: ActivityFit.height(width: inner, within: 96...116))
        let fit = ActivityFit(range.days, width: area.width, height: area.height), size = Size(fit, area: area)
        let grid = ActivityGrid(activity.totals(last: range.days, of: services, now: now), rows: fit.rows, unit: unit, since: activity.firstDay(of: services), label: Int((25 / size.step.width).rounded(.up)))
        OverviewCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Heading(pointer: pointer, unit: unit, text: text)
                    Spacer(minLength: 0)
                    ChoicePills(choices: [(.sixty, text("%d days", 60)), (.half, text("Half a year")), (.year, text("1 year"))], selection: $range).fixedSize()
                }
                VStack(alignment: .leading, spacing: 5) {
                    squares(grid, size)
                    ZStack(alignment: .topLeading) {
                        Color.clear
                        ForEach(grid.months, id: \.column) { month in
                            Text(text.date(month.date, "LLL")).font(.system(size: 10)).foregroundStyle(.secondary).fixedSize().offset(x: CGFloat(month.column) * size.step.width)
                        }
                    }.frame(width: area.width, height: 12, alignment: .leading)
                }
                // The choices above stay buttons of their own.
                summary(grid, wide: inner >= 520).accessibilityElement(children: .combine)
            }
        }
    }
    /// One drawing however many squares there are. Only the frame of the pointed one is a view of its own.
    private func squares(_ grid: ActivityGrid, _ size: Size) -> some View {
        Squares(grid: grid, size: size, levels: [0.06, 0.22, 0.42, 0.64, 0.90], scheme: scheme).equatable()
        .frame(width: size.area.width, height: size.area.height).contentShape(Rectangle())
        .onContinuousHover { phase in
            guard case .active(let point) = phase, size.step.width > 0, size.step.height > 0 else { pointer.cell = nil; return }
            let column = Int(point.x / size.step.width), row = Int(point.y / size.step.height)
            let cell = point.x >= 0 && point.y >= 0 && grid.columns.indices.contains(column) && grid.columns[column].indices.contains(row) ? grid.columns[column][row] : nil
            if cell != pointer.cell { pointer.place = (column, row); pointer.cell = cell }
        }
        .overlay(alignment: .topLeading) { Outline(pointer: pointer, size: size) }
        #if ONBOARDING_PREVIEW
        .onReceive(NotificationCenter.default.publisher(for: CyclesCard.rest)) { note in
            guard let place = note.object as? [String], place.first == "activity", let ago = place.last.flatMap({ Int($0) }) else { return }
            let row = grid.columns[0].count - 1 - ago % grid.columns[0].count, column = grid.columns.count - 1 - ago / grid.columns[0].count
            pointer.place = (column, row); pointer.cell = grid.columns[column][row]
        }
        #endif
    }
    /// Drawn again only when the squares change, as a few plain shapes: see `Sketch`.
    private struct Squares: View, Equatable {
        let grid: ActivityGrid, size: Size, levels: [Double], scheme: ColorScheme
        var body: some View { SketchView(sketch: sketch) }
        private var sketch: Sketch {
            let sketch = Sketch(size: size.area), pen = sketch.pen
            var filled = [Path](repeating: Path(), count: levels.count), empty = Path()
            for (column, cells) in grid.columns.enumerated() {
                for (row, cell) in cells.enumerated() {
                    guard let cell else { continue }
                    let square = CGRect(origin: size.origin(column, row), size: size.cell)
                    if cell.isRecorded { filled[cell.level].addPath(Path(roundedRect: square, cornerRadius: size.radius)) }
                    else { empty.addPath(Path(roundedRect: square.insetBy(dx: 0.5, dy: 0.5), cornerRadius: size.radius)) }
                }
            }
            for (level, path) in filled.enumerated() { pen.fill(path, .primary.opacity(levels[level])) }
            pen.stroke(empty, .primary.opacity(0.13), lineWidth: 1)
            return sketch
        }
    }
    /// The title, or the day under the pointer.
    private struct Heading: View {
        let pointer: Pointer, unit: UsageUnit, text: WindowText
        var body: some View {
            if let cell = pointer.cell {
                let figures = text.figures(cell.day.tokens, cell.day.cost, unit, compact: true)
                CardTitle(title: text.date(cell.date, "MM/dd"), detail: cell.isRecorded ? [figures.main, figures.other].compactMap { $0 }.filter { $0 != "—" }.joined(separator: " · ") : text("No records yet")).monospacedDigit()
            } else { CardTitle(title: text("Daily activity")) }
        }
    }
    private struct Outline: View {
        let pointer: Pointer, size: Size
        var body: some View {
            if pointer.cell != nil, let place = pointer.place {
                let origin = size.origin(place.column, place.row)
                RoundedRectangle(cornerRadius: size.radius).strokeBorder(Color.primary, lineWidth: 1.25).frame(width: size.cell.width, height: size.cell.height)
                    .offset(x: origin.x, y: origin.y).allowsHitTesting(false)
            }
        }
    }
    /// Four facts in one line, or two by two.
    private func summary(_ grid: ActivityGrid, wide: Bool) -> some View {
        let facts = grid.summary(unit), sum = ServiceTokens.sum(grid.cells.map(\.day)), figures = text.figures(sum?.tokens ?? 0, sum?.cost, unit, compact: true)
        let since = grid.cells.contains { !$0.isRecorded } ? grid.cells.first(where: \.isRecorded).map { text("Recorded since %@", text.date($0.date, "yyyy/MM/dd")) } : nil
        let days = fact(text("Days used"), text("%d of %d", facts.active, grid.cells.filter(\.isRecorded).count)).help(since ?? "")
        let streak = fact(text("Longest streak"), text("%d days", facts.streak))
        let busiest = fact(text("Busiest day"), facts.busiest.map { text.date($0.date, "MM/dd") + " · " + text.figures($0.tokens, $0.cost, unit, compact: true).main } ?? "—")
        let total = fact(text("Total"), [figures.main, figures.other].compactMap { $0 }.joined(separator: " · "))
        return Group {
            if wide { HStack(spacing: 18) { days; streak; busiest; total } }
            else {
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 4) {
                    GridRow { days; streak }
                    GridRow { total; busiest }
                }
            }
        }
    }
    private func fact(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 12, design: .serif)).monospacedDigit()
        }.lineLimit(1).minimumScaleFactor(0.7)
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
                VStack(spacing: 0) {
                    ForEach(models) { model in
                        // Rows move apart a little beside a taller card.
                        if model.id != models.first?.id { Spacer(minLength: 8).frame(maxHeight: 16) }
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
