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
            Text(text("USD covers this Mac only: %d%% of the tokens", percent)).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
}

/// Today's tokens over the line of the past two weeks.
struct TodayCard: View {
    let days: [ServiceTokens.Day]
    let text: WindowText
    @State private var pointed: Date?
    var body: some View {
        let today = days.last?.tokens ?? 0, todayCost = days.last?.cost, day = days.first { $0.date == pointed }
        let yesterday = days.dropLast().last
        let hasAnyCost = days.contains { $0.cost?.hasValue == true }
        OverviewCard {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    CardTitle(title: text("Today's tokens"))
                    if hasAnyCost {
                        InfoButton(text: text("API-equivalent USD is estimated from logs on this Mac using public API rates. “+” marks tokens without public pricing. Non-USD services are excluded."))
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    BigFigure(value: text.tokens(today)).layoutPriority(1)
                    if let todayCost, todayCost.hasValue {
                        Text(text.cost(todayCost, approx: todayCost.usd > 0))
                            .font(.system(size: 15, design: .serif)).monospacedDigit()
                            .foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                            .contentTransition(.numericText())
                            .help(costNote(todayCost, text: text))
                    }
                }
                CostCoverage(days: days.suffix(1), text: text)
                Text(day.map { text.date($0.date, "MM/dd") + "  " + text.tokens($0.tokens) + inlineCostSuffix($0, text: text) }
                     ?? (text("Yesterday %@", text.tokens(yesterday?.tokens ?? 0)) + inlineCostSuffix(yesterday, text: text)))
                    .font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                curve.frame(minHeight: 46, idealHeight: 100)
                Text(text("Last %d days", days.count)).font(.system(size: 10)).foregroundStyle(.tertiary).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }
    /// Drawn by hand: every drawing of a Swift Charts view takes over 200 MB of graphics memory for a moment, and this one is always on show.
    private var curve: some View {
        let top = max(1, Double(days.map(\.tokens).max() ?? 1)) * 1.08, values = days.map { Double($0.tokens) / top }
        let marked = days.firstIndex { $0.date == pointed } ?? days.count - 1
        return GeometryReader { area in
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
        }
        .accessibilityElement().accessibilityLabel(text("Last %d days", days.count))
        .accessibilityValue(days.map { text.date($0.date, "MM/dd") + " " + text.tokens($0.tokens) }.joined(separator: ", "))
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

/// The week as stacked days, with the apps that used the tokens from most to least. The list is also the legend.
struct WeekCard: View {
    let services: [ServiceTokens]
    /// Every connected service, so that a colour does not depend on who is in the chart.
    let connected: [String]
    let text: WindowText
    @State private var pointed: Int?
    @Environment(\.colorScheme) private var scheme
    private func value(_ service: ServiceTokens) -> Int64 { pointed.map { service.days[$0].tokens } ?? service.total }
    private func cost(_ service: ServiceTokens) -> CostEstimate? { pointed.map { service.days[$0].cost } ?? service.cost }
    private func shown(_ service: ServiceTokens) -> [ServiceTokens.Day] { pointed.map { [service.days[$0]] } ?? service.days }
    private func rowNote(_ service: ServiceTokens) -> String {
        [ServiceTokens.costCoverage(shown(service)).map { text("USD covers this Mac only: %d%% of the tokens", $0) } ?? "", costNote(cost(service), text: text)].filter { !$0.isEmpty }.joined(separator: "\n")
    }
    private func color(_ service: ServiceTokens) -> Color { services.count > 1 ? ServiceInk.color(service.id, among: connected, scheme) : ServiceInk.alone }
    var body: some View {
        let totalCost = CostEstimate.sum(services.compactMap { cost($0) })
        let anyCost = services.contains { (cost($0)?.usd ?? 0) > 0 }
        let weekHasAnyCost = services.contains { $0.cost?.hasValue == true }
        let infoText = text("Today is included. Codex counts each account with all its devices. Claude and Antigravity count what was used on this Mac.")
            + (weekHasAnyCost ? "\n\n" + text("API-equivalent USD is estimated from logs on this Mac using public API rates. “+” marks tokens without public pricing. Non-USD services are excluded.") : "")
        OverviewCard {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    CardTitle(title: pointed.flatMap { day in services.first.map { text.date($0.days[day].date, "MM/dd") } } ?? text("Tokens, last 7 days"))
                    if pointed == nil { InfoButton(text: infoText) }
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    BigFigure(value: text.tokens(services.reduce(0) { $0 + value($1) })).layoutPriority(1)
                    if let totalCost, totalCost.hasValue {
                        Text(text.cost(totalCost, approx: totalCost.usd > 0))
                            .font(.system(size: 15, design: .serif)).monospacedDigit()
                            .foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                            .contentTransition(.numericText())
                            .help(costNote(totalCost, text: text))
                    }
                }
                CostCoverage(days: services.flatMap { shown($0) }, text: text)
                bars.frame(minHeight: 40).padding(.vertical, 4)
                VStack(spacing: 4) {
                    ForEach(services) { service in
                        let serviceCost = cost(service)
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 2).fill(color(service)).frame(width: 8, height: 8).accessibilityHidden(true)
                            Text(service.title).font(.system(size: 11.5)).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer(minLength: 4)
                            Text(text.tokens(value(service))).font(.system(size: 12, design: .serif)).monospacedDigit().fixedSize()
                            if anyCost {
                                if let serviceCost, serviceCost.usd > 0 {
                                    Text(text.cost(serviceCost, compact: true))
                                        .font(.system(size: 11.5, design: .serif)).monospacedDigit()
                                        .foregroundStyle(.secondary).fixedSize()
                                        .frame(minWidth: 48, alignment: .trailing)
                                        .help(rowNote(service))
                                } else {
                                    Text("—")
                                        .font(.system(size: 11.5, design: .serif))
                                        .foregroundStyle(.tertiary).fixedSize()
                                        .frame(minWidth: 48, alignment: .trailing)
                                        .help(rowNote(service))
                                }
                            }
                        }.accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
    private var bars: some View {
        let count = services.first?.days.count ?? 0
        let totals = (0..<count).map { day in services.reduce(0) { $0 + Double($1.days[day].tokens) } }, top = max(1, totals.max() ?? 1)
        return GeometryReader { area in
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(0..<count, id: \.self) { day in
                    VStack(spacing: 1) {
                        Spacer(minLength: 0)
                        // The largest service stands at the bottom, where days compare best.
                        ForEach(services.reversed()) { service in
                            let height = area.size.height * Double(service.days[day].tokens) / top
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

// MARK: Resets

struct ResetsCard: View {
    let resets: [UpcomingReset]
    let now: Date
    let text: WindowText
    var body: some View {
        let shown = UpcomingReset.listed(resets, limit: 6)
        OverviewCard {
            VStack(alignment: .leading, spacing: 4) {
                CardTitle(title: text("Upcoming resets"))
                if let first = shown.first {
                    BigFigure(value: QuotaFormat.countdown(to: first.date, now: now))
                    row(first, leads: true)
                    Divider().padding(.vertical, 4)
                    VStack(spacing: 5) { ForEach(shown.dropFirst()) { row($0, leads: false) } }
                }
            }.fixedSize(horizontal: false, vertical: true) // Names may shrink to fit the width, never the height.
        }
    }
    /// The mark tells the service, so an account needs only its own name here.
    private func row(_ item: UpcomingReset, leads: Bool) -> some View {
        Button { AppNavigator.shared.destination = .source(item.source.id) } label: {
            HStack(spacing: 5) {
                ServiceMark(familyID: item.source.familyID, size: 12).frame(width: 13)
                Group { if let nickname = item.source.nickname { Text(nickname).italic() } else { Text(item.source.title) } }
                    .font(.system(size: 12, design: .serif)).lineLimit(1).minimumScaleFactor(0.65).layoutPriority(1)
                Text(kind(item)).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                Spacer(minLength: 0)
                if !leads { Text(QuotaFormat.countdown(to: item.date, now: now)).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).fixedSize() }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).help(text.clock(item.date)).accessibilityElement(children: .combine)
    }
    private func kind(_ item: UpcomingReset) -> String {
        switch item.kind {
        case .fiveHour: text("5H")
        case .longer: item.source.windows.contains { $0.name == item.windowName && $0.span == .weekly } ? text("WEEKLY") : text(item.windowName ?? "")
        case .credit: text("Reset credits") + (item.creditCount.map { " ×\($0)" } ?? "")
        }
    }
}

// MARK: Quotas

/// Every source in the order of the sidebar, all drawn alike.
struct QuotaListCard: View {
    @ObservedObject var model: SnapshotController
    let sources: [SourcePresentation]
    let now: Date
    let width: CGFloat
    let text: WindowText
    /// The account to switch to, kept while the dialog closes so that its title does not change.
    @State private var requested: ProviderAccount?
    @State private var confirming = false
    @State private var hovered: String?
    @Environment(\.colorScheme) private var scheme
    private static let spacing: CGFloat = 16
    private var nameWidth: CGFloat { min(240, max(150, width * 0.27)) }
    /// Room for "Switch" only where some account can be switched at all.
    private var actionWidth: CGFloat { model.accounts.isEmpty ? 10 : 58 }

    var body: some View {
        OverviewCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
                    CardTitle(title: text("Quota"), detail: sources.compactMap(\.updatedAt).max().map { text("Updated %@", text.ago($0, now: now)) }).frame(width: nameWidth, alignment: .leading)
                    let headed = sources.contains { $0.rowColumns != nil }
                    ForEach(["5H", "WEEKLY"], id: \.self) { key in
                        Text(headed ? text(key) : "").font(.system(size: 10.5, weight: .medium)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    }.accessibilityHidden(true)
                    Color.clear.frame(width: actionWidth, height: 1)
                }.padding(.horizontal, 14).padding(.top, 13).padding(.bottom, 5)
                ForEach(sources) { source in row(source) }
            }.padding(.bottom, 7)
        }
        .confirmationDialog(text("Switch to %@?", requested?.signature ?? ""), isPresented: $confirming) {
            if let requested {
                Button(text("Switch")) {
                    // The account may have lost its login since the button was drawn; its page then goes on with signing in.
                    if !requested.switchOption(currentIdentity: model.currentCodexIdentity).canSwitch { open(requested.sourceID) }
                    model.switchCodexAccount(requested)
                }
            }
            Button(text("Cancel"), role: .cancel) { }
        } message: { Text(text("This restarts Codex and interrupts running tasks.")) }
    }
    private func open(_ id: String) { AppNavigator.shared.destination = .source(id) }

    private func row(_ source: SourcePresentation) -> some View {
        HStack(alignment: .top, spacing: Self.spacing) {
            HStack(spacing: 8) {
                ServiceMark(familyID: source.familyID).frame(width: 16)
                SourceTitle(source: source, size: 13.5)
            }.frame(width: nameWidth, alignment: .leading).frame(minHeight: 19)
            VStack(spacing: 7) {
                if !model.enabled(source.id) { note(text("Paused")) }
                else if source.windows.isEmpty { balance(source) }
                else { ForEach(source.pools) { pool($0, of: source) } }
            }.opacity(source.isStale ? 0.5 : 1)
            // The space stays even without a button, so every row's columns line up.
            ZStack(alignment: .trailing) { Color.clear; action(source) }.frame(width: actionWidth, height: 19)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(Color.primary.opacity(hovered == source.id ? 0.045 : 0), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle()).onTapGesture { open(source.id) }
        .padding(.horizontal, 6)
        .onHover { hovered = $0 ? source.id : hovered == source.id ? nil : hovered }
        .help([source.accountLabel, source.plan, source.isStale ? source.updatedAt.map { text("Updated %@", text.ago($0, now: now)) } : nil].compactMap { $0 }.joined(separator: " · "))
        .accessibilityElement(children: .contain).accessibilityAddTraits(.isButton).accessibilityAction { open(source.id) }
    }
    /// Two columns that always mean the same periods. Any other period brings its own name along.
    @ViewBuilder private func pool(_ pool: QuotaPool, of source: SourcePresentation) -> some View {
        let named = source.pools.count > 1 ? pool.name.map { text($0) } : nil
        if pool.fiveHour != nil || pool.weekly != nil {
            HStack(alignment: .top, spacing: Self.spacing) { cell(pool.fiveHour, label: pool.fiveHour == nil ? nil : named); cell(pool.weekly, label: pool.fiveHour == nil ? named : nil) }
        }
        if !pool.others.isEmpty {
            HStack(alignment: .top, spacing: Self.spacing) { cell(pool.others[0], label: text(pool.others[0].name)); cell(pool.others.dropFirst().first, label: pool.others.dropFirst().first.map { text($0.name) }) }
        }
    }
    @ViewBuilder private func cell(_ window: QuotaWindowPresentation?, label: String?) -> some View {
        if let window {
            let tint = window.tone.color(scheme)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(QuotaFormat.percentage(window.remaining)).font(.system(size: 15, design: .serif)).monospacedDigit().foregroundStyle(tint ?? .primary).fixedSize()
                    if let label { Text(label).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1) }
                    Spacer(minLength: 2)
                    if let reset = window.resetAt {
                        Text(window.notStarted ? text("Not started") : QuotaFormat.countdown(to: reset, now: now))
                            .font(.system(size: 10.5)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                QuotaBar(remaining: window.remaining, tint: tint, height: 4)
            }.frame(maxWidth: .infinity)
        } else { Color.clear.frame(maxWidth: .infinity).frame(height: 1) }
    }
    private func balance(_ source: SourcePresentation) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let headline = source.headline {
                Text(headline).font(.system(size: 15, design: .serif)).monospacedDigit()
                Text(text(source.headlineLabel)).font(.system(size: 10)).foregroundStyle(.secondary)
            } else { Text(text("No data yet")).font(.system(size: 11)).foregroundStyle(.secondary) }
            Spacer(minLength: 0)
        }.frame(minHeight: 19)
    }
    private func note(_ value: String) -> some View { Text(value).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 19, alignment: .leading) }

    /// Signing in again, switching to another saved account, or nothing. No service is named here.
    @ViewBuilder private func action(_ source: SourcePresentation) -> some View {
        let account = model.accounts.first { $0.sourceID == source.id }
        if let account, model.switchingAccountID == account.id { ProgressView().controlSize(.mini) }
        else if case .signInRequired = source.status { quiet(text("Sign In")) { open(source.id) } }
        else if source.isCurrentLogin == true { Text(text("Current")).font(.system(size: 11)).foregroundStyle(.secondary) }
        else if let account {
            quiet(text("Switch")) {
                if account.switchOption(currentIdentity: model.currentCodexIdentity).canSwitch { requested = account; confirming = true }
                else { open(source.id); model.switchCodexAccount(account) }
            }.disabled(model.switchingAccountID != nil || model.signingIn)
        }
    }
    private func quiet(_ title: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 8).padding(.vertical, 2.5)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

// MARK: Habits

/// One square a day, darker the more was used that day.
struct ActivityCard: View {
    let days: [ServiceTokens.Day]
    let width: CGFloat
    let text: WindowText
    @State private var pointed: ActivityGrid.Cell?
    @Environment(\.colorScheme) private var scheme
    private static let cell: CGFloat = 11, gap: CGFloat = 3
    private static let levels: [Double] = [0.06, 0.22, 0.42, 0.64, 0.90]
    var body: some View {
        let step = Self.cell + Self.gap
        let grid = ActivityGrid(days, weeks: min(52, max(4, Int((width - 28 + Self.gap) / step))))
        OverviewCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    CardTitle(title: text("Daily activity"))
                    Spacer()
                    if let pointed {
                        Text(text.date(pointed.date, "MM/dd") + "  " + text.tokens(pointed.tokens) + inlineCostSuffix(days.first { $0.date == pointed.date }, text: text)).font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: Self.gap) {
                        ForEach(grid.weeks.indices, id: \.self) { week in
                            VStack(spacing: Self.gap) {
                                ForEach(0..<7, id: \.self) { day in
                                    if let cell = grid.weeks[week][day] {
                                        RoundedRectangle(cornerRadius: 2.5).fill(Color.primary.opacity(Self.levels[cell.level]))
                                            .overlay { if pointed == cell { RoundedRectangle(cornerRadius: 2.5).strokeBorder(Color.primary, lineWidth: 1) } }
                                            .frame(width: Self.cell, height: Self.cell)
                                            .onHover { if $0 { pointed = cell } else if pointed == cell { pointed = nil } }
                                    } else { Color.clear.frame(width: Self.cell, height: Self.cell) }
                                }
                            }
                        }
                    }
                    ZStack(alignment: .topLeading) {
                        Color.clear.frame(height: 12)
                        ForEach(grid.months, id: \.week) { month in
                            Text(text.date(month.date, "LLL")).font(.system(size: 10)).foregroundStyle(.tertiary).fixedSize().offset(x: CGFloat(month.week) * step)
                        }
                    }
                }
                Spacer(minLength: 0)
                HStack(spacing: 3) {
                    Text(text("%d active days in the past year", days.filter { $0.tokens > 0 }.count)).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    Text(text("Less")).font(.system(size: 10)).foregroundStyle(.tertiary)
                    ForEach(Self.levels.indices, id: \.self) { RoundedRectangle(cornerRadius: 2).fill(Color.primary.opacity(Self.levels[$0])).frame(width: 8, height: 8) }.accessibilityHidden(true)
                    Text(text("More")).font(.system(size: 10)).foregroundStyle(.tertiary)
                }
            }
        }.accessibilityElement(children: .combine)
    }
}

/// The models behind the tokens, for the period one picks.
struct ModelsCard: View {
    let activity: TokenActivity
    let services: [String]
    let connected: [String]
    let now: Date
    let text: WindowText
    @AppStorage("overview.modelDays") private var days = 7
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let models = Array(activity.models(last: days, of: services, now: now).prefix(5)), top = Double(models.first?.tokens ?? 1), mixed = Set(models.map(\.makerID)).count > 1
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
                    HStack(spacing: 2) {
                        period(1, text("Today")); period(7, text("%d days", 7)); period(30, text("%d days", 30))
                    }
                }
                if models.isEmpty { Text(text("No records yet")).font(.system(size: 12)).foregroundStyle(.secondary) }
                VStack(spacing: 8) {
                    ForEach(models) { model in
                        VStack(spacing: 4) {
                            HStack(spacing: 6) {
                                mark(model).frame(width: 14)
                                Text(model.name).font(.system(size: 12)).lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 4)
                                Text(text.tokens(model.tokens)).font(.system(size: 12, design: .serif)).monospacedDigit().foregroundStyle(anyCost ? .primary : .secondary).fixedSize()
                                if anyCost {
                                    if let cost = model.cost, cost.usd > 0 {
                                        Text(text.cost(cost, compact: true))
                                            .font(.system(size: 11.5, design: .serif)).monospacedDigit()
                                            .foregroundStyle(.secondary).fixedSize()
                                            .frame(minWidth: 48, alignment: .trailing)
                                            .help(costNote(cost, text: text))
                                    } else {
                                        Text("—")
                                            .font(.system(size: 11.5, design: .serif))
                                            .foregroundStyle(.tertiary).fixedSize()
                                            .frame(minWidth: 48, alignment: .trailing)
                                            .help(costNote(model.cost, text: text))
                                    }
                                }
                            }
                            QuotaBar(remaining: 100 * Double(model.tokens) / max(1, top), tint: mixed ? ServiceInk.color(model.makerID ?? "", among: connected, scheme) : ServiceInk.alone, height: 3)
                        }.accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
    private func period(_ value: Int, _ title: String) -> some View {
        Button { days = value } label: {
            Text(title).font(.system(size: 10.5, weight: days == value ? .semibold : .regular)).foregroundStyle(days == value ? .primary : .secondary)
                .padding(.horizontal, 6).padding(.vertical, 2).background(Color.primary.opacity(days == value ? 0.08 : 0), in: Capsule()).contentShape(Capsule()).fixedSize()
        }.buttonStyle(.plain).accessibilityAddTraits(days == value ? .isSelected : [])
    }
    @ViewBuilder private func mark(_ model: ModelTokens) -> some View {
        if model.makerID == "gemini" { Image(systemName: "sparkle").font(.system(size: 12)).accessibilityHidden(true) } else { ServiceMark(familyID: model.makerID ?? "", size: 13) }
    }
}
