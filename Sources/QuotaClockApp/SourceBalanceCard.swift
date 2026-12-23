import SwiftUI
import QuotaCore

/// A balance over what went out of it on each day, both along the same days.
struct SourceBalanceCard: View {
    let meter: Meter
    /// Nil until they have been read.
    let history: QuotaHistory?
    let course: BalanceCourse?
    let readAt: Date
    let width: CGFloat
    let text: WindowText
    @State private var chosen: Int?
    /// A week, or a month as soon as there is more than a week to see.
    private var range: Int { chosen ?? ((course?.recordedSince).map { Date.now.timeIntervalSince($0) > 7 * 86_400 } == true ? 30 : 7) }

    var body: some View {
        OverviewCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    CardTitle(title: text("Balance and spending"))
                    InfoButton(text: text("Worked out from the recorded balance: a drop is spending, a rise is a top-up. Between two readings only the difference is known. A gift that expires counts as spending."))
                    Spacer(minLength: 8)
                    if course != nil { ChoicePills(choices: [7, 30, 90].map { ($0, text("%d days", $0)) }, selection: Binding(get: { range }, set: { chosen = $0 })) }
                }
                if let history, let course {
                    let days = Array(course.days.suffix(range))
                    if let first = days.first?.date, let end = days.last.flatMap({ Calendar.current.date(byAdding: .day, value: 1, to: $0.date) }) {
                        let chart = QuotaChart(history: history, balance: meter.id, value: NSDecimalNumber(decimal: meter.value).doubleValue, domain: first...end, readAt: readAt)
                        BalanceChart(chart: chart, days: days, topUps: course.topUps(last: range), width: width - 28, text: text, format: meter.formatted)
                    }
                    facts(course, days)
                } else { Color.clear.frame(height: BalanceChart.height + 24) }
            }
        }
    }
    private func facts(_ course: BalanceCourse, _ days: [BalanceCourse.Day]) -> some View {
        let spent = course.spent(last: range) ?? 0, paid = course.topUps(last: range).reduce(0) { $0 + $1.amount }
        let busiest = days.filter { ($0.spent ?? 0) >= 0.005 }.max { $0.spent ?? 0 < $1.spent ?? 0 }
        var all: [(String, String)] = []
        if let busiest {
            all.append((text("Spending"), meter.formatted(spent)))
            if let mean = course.mean(last: range) { all.append((text("Daily average"), meter.formatted(mean))) }
            all.append((text("Busiest day"), text.date(busiest.date, "MM/dd") + " · " + meter.formatted(busiest.spent ?? 0)))
        }
        if paid > 0 { all.append((text("Topped up"), meter.formatted(paid))) }
        let since = course.recordedSince.flatMap { first in first > days.first?.date ?? first ? text("Recorded since %@", text.date(first, "MM/dd HH:mm")) : nil }
        // The last ones give way where the line is short.
        return ViewThatFits(in: .horizontal) {
            ForEach((0...all.count).reversed(), id: \.self) { count in
                HStack(spacing: 20) {
                    if busiest == nil { Text(text("Nothing spent in this time")).foregroundStyle(.secondary) }
                    ForEach(all.prefix(count), id: \.0) { fact in
                        HStack(alignment: .firstTextBaseline, spacing: 6) { Text(fact.0).foregroundStyle(.secondary); Text(fact.1).font(.system(size: 12, design: .serif)).monospacedDigit() }.accessibilityElement(children: .combine)
                    }
                    Spacer(minLength: 0)
                    if let since { Text(since).monospacedDigit().foregroundStyle(.secondary) }
                }.fixedSize(horizontal: false, vertical: true)
            }
        }.font(.system(size: 11)).lineLimit(1).frame(maxWidth: .infinity, minHeight: 16, maxHeight: 16, alignment: .leading)
    }
}
extension Meter {
    /// Another amount in the unit of this one.
    func formatted(_ amount: Double) -> String { var other = self; other.value = Decimal((amount * 100).rounded() / 100); return other.formattedValue }
}

private struct BalanceChart: View {
    private static let curve: CGFloat = 112, gap: CGFloat = 30, bars: CGFloat = 40, foot: CGFloat = 18
    static let height = 8 + curve + gap + bars + foot
    let chart: QuotaChart
    let days: [BalanceCourse.Day]
    let topUps: [BalanceCourse.TopUp]
    let width: CGFloat
    let text: WindowText
    let format: (Double) -> String

    /// Where a time, a balance and a day are on the drawing.
    fileprivate struct Place {
        let left: CGFloat, width: CGFloat, domain: ClosedRange<Date>, top: Double, most: Double, count: Int
        var slot: CGFloat { width / CGFloat(max(1, count)) }
        var bar: CGFloat { min(26, max(2, slot * 0.62)) }
        let floor: CGFloat = 8 + BalanceChart.curve, base: CGFloat = 8 + BalanceChart.curve + BalanceChart.gap + BalanceChart.bars
        func x(_ date: Date) -> CGFloat { left + width * min(1, max(0, date.timeIntervalSince(domain.lowerBound) / domain.upperBound.timeIntervalSince(domain.lowerBound))) }
        func y(_ value: Double) -> CGFloat { floor - BalanceChart.curve * min(1, max(0, value / top)) }
        func point(_ point: QuotaChart.Point) -> CGPoint { CGPoint(x: x(point.at), y: y(point.value)) }
        func middle(_ day: Int) -> CGFloat { left + slot * (CGFloat(day) + 0.5) }
        func height(_ spent: Double) -> CGFloat { most > 0 ? BalanceChart.bars * spent / most : 0 }
    }
    private var place: Place {
        let highest = max(1, chart.points.map(\.value).max() ?? 1), most = days.compactMap(\.spent).max() ?? 0, small = NSFont.systemFont(ofSize: 10)
        let names = (QuotaCurve.levels(to: highest * 1.15) + [most]).map { Sketch.size(of: format($0), small).width }.max() ?? 0
        // Room for the last figure where the line ends near the right side.
        let last = chart.points.last.map { Sketch.size(of: format($0.value), Sketch.serif(14)).width + 12 } ?? 0
        let free = (width - names - 8) / CGFloat(max(1, days.count)) * (1 - share), room = max(0, last - free)
        return Place(left: names + 8, width: max(40, width - names - 8 - room), domain: chart.domain, top: highest * 1.15, most: most, count: days.count)
    }
    /// How much of the last day has passed at the last reading.
    private var share: CGFloat {
        guard let last = chart.points.last?.at, let day = days.last?.date, last > day else { return 1 }
        return min(1, last.timeIntervalSince(day) / 86_400)
    }
    var body: some View {
        let place = place
        ZStack(alignment: .topLeading) {
            SketchView(sketch: sketch(place)).accessibilityHidden(true)
            if chart.points.isEmpty { Text(text("No readings in this period yet.")).font(.system(size: 12)).foregroundStyle(.secondary).frame(width: width, height: place.floor) }
            Pointer(chart: chart, days: days, topUps: topUps, place: place, width: width, text: text, format: format)
        }
        .frame(width: width, height: Self.height, alignment: .topLeading)
        .accessibilityElement().accessibilityLabel(text("Balance and spending"))
        .accessibilityValue(([chart.points.last.map { text("Balance") + " " + format($0.value) }].compactMap { $0 }
            + days.filter { ($0.spent ?? 0) >= 0.005 }.map { text.date($0.date, "MM/dd") + " " + format($0.spent ?? 0) }).joined(separator: ", "))
    }
    private func sketch(_ place: Place) -> Sketch {
        let sketch = Sketch(size: CGSize(width: width, height: Self.height)), pen = sketch.pen
        func level(_ y: CGFloat, _ name: String) {
            pen.stroke(Path { $0.move(to: CGPoint(x: place.left, y: y)); $0.addLine(to: CGPoint(x: width, y: y)) }, .primary.opacity(0.09), lineWidth: 0.75)
            pen.draw(Text(name).font(.system(size: 10)).foregroundStyle(.secondary), at: CGPoint(x: place.left - 8, y: y), anchor: .trailing)
        }
        for value in QuotaCurve.levels(to: place.top) { level(place.y(value), format(value)) }
        level(place.base, format(0))
        if place.most > 0 { pen.draw(Text(format(place.most)).font(.system(size: 10)).foregroundStyle(.secondary), at: CGPoint(x: place.left - 8, y: place.base - Self.bars), anchor: .trailing) }
        pen.draw(Text(text("Spent per day")).font(.system(size: 10)).foregroundStyle(.secondary), at: CGPoint(x: place.left, y: place.floor + 11), anchor: .leading)

        // Days, counted back from today, as many as have room for their names.
        let wide = Sketch.size(of: "00/00", .systemFont(ofSize: 10)).width + 12, step = [1, 2, 5, 10, 15, 30].first { place.slot * CGFloat($0) >= wide } ?? 30
        for index in stride(from: days.count - 1, through: 0, by: -step) {
            let name = index == days.count - 1 ? text("Today") : text.date(days[index].date, "MM/dd"), half = Sketch.size(of: name, .systemFont(ofSize: 10)).width / 2
            pen.draw(Text(name).font(.system(size: 10)).foregroundStyle(.secondary), at: CGPoint(x: min(place.middle(index), width - half), y: Self.height - 6))
        }
        for (index, day) in days.enumerated() {
            guard let spent = day.spent else { continue }
            // Nothing spent leaves a mark, nothing known leaves none.
            let height = spent >= 0.005 ? max(2, place.height(spent)) : 0, box = CGRect(x: place.middle(index) - place.bar / 2, y: place.base - max(2, height), width: place.bar, height: max(2, height))
            pen.fill(Path(roundedRect: box, cornerRadius: min(2, box.height / 2)), .primary.opacity(height > 0 ? 0.5 : 0.2))
        }

        if chart.points.count > 1 {
            pen.fill(Path { path in
                path.move(to: CGPoint(x: place.x(chart.points[0].at), y: place.floor)); chart.points.forEach { path.addLine(to: place.point($0)) }
                path.addLine(to: CGPoint(x: place.x(chart.points[chart.points.count - 1].at), y: place.floor)); path.closeSubpath()
            }, .primary.opacity(0.06))
        }
        for bridge in chart.bridges {
            pen.stroke(Path { $0.move(to: place.point(bridge.from)); $0.addLine(to: place.point(bridge.to)) }, .primary.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.5, 4]))
        }
        for line in Dictionary(grouping: chart.points, by: \.segment).values where line.count > 1 {
            pen.stroke(Path { path in path.move(to: place.point(line[0])); line.dropFirst().forEach { path.addLine(to: place.point($0)) } }, .primary.opacity(0.85), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        guard let last = chart.points.last else { return sketch }
        let at = place.point(last), size = Sketch.size(of: format(last.value), Sketch.serif(14))
        // Payments, by their amount as long as the names keep clear of each other and of the last figure.
        var free = at.x - 6
        for paid in topUps {
            let name = "+" + format(paid.amount), half = Sketch.size(of: name, .systemFont(ofSize: 10)).width / 2, x = place.x(paid.at), y = place.y(paid.balance)
            pen.fill(Path(ellipseIn: CGRect(x: x - 3, y: y - 3, width: 6, height: 6)), .primary)
            guard x + half < free, x - half > place.left else { continue }
            pen.draw(Text(name).font(.system(size: 10)).foregroundStyle(.secondary), at: CGPoint(x: x, y: y - 10)); free = x - half - 6
        }
        pen.fill(Path(ellipseIn: CGRect(x: at.x - 4, y: at.y - 4, width: 8, height: 8)), .primary)
        pen.draw(Text(format(last.value)).font(.system(size: 14, design: .serif)), at: CGPoint(x: min(at.x + 8, width - size.width), y: min(place.floor - size.height / 2, max(size.height / 2, at.y))), anchor: .leading)
        return sketch
    }

    /// The only part that follows the pointer, so that moving it draws nothing else again.
    private struct Pointer: View {
        let chart: QuotaChart, days: [BalanceCourse.Day], topUps: [BalanceCourse.TopUp], place: Place, width: CGFloat, text: WindowText, format: (Double) -> String
        @State private var pointed: Int?
        var body: some View {
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
                    guard case .active(let at) = phase, at.x >= place.left, at.x <= place.left + place.width else { pointed = nil; return }
                    let next = min(days.count - 1, max(0, Int((at.x - place.left) / place.slot)))
                    if next != pointed { pointed = next }
                }
                if let pointed, days.indices.contains(pointed) {
                    let said = said(pointed), room = said.reduce(0) { $0 + Sketch.size(of: $1.title, .systemFont(ofSize: 10)).width + Sketch.size(of: $1.value, Sketch.serif(12.5)).width + 5 } + CGFloat(said.count - 1) * 12 + 18
                    RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.07)).frame(width: max(place.slot, place.bar + 4), height: place.base - 4)
                        .offset(x: place.middle(pointed) - max(place.slot, place.bar + 4) / 2, y: 4)
                    // Between the balance and the days, where it covers neither.
                    HStack(spacing: 12) {
                        ForEach(said, id: \.title) { part in
                            HStack(alignment: .firstTextBaseline, spacing: 5) { Text(part.title).font(.system(size: 10)).foregroundStyle(.secondary); if !part.value.isEmpty { Text(part.value).font(.system(size: 12.5, design: .serif)) } }
                        }
                    }
                    .monospacedDigit().fixedSize().padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.12)))
                    .offset(x: min(max(place.left - 6, place.middle(pointed) - room / 2), max(0, width - room)), y: place.floor + 3)
                }
            }.accessibilityHidden(true)
            #if ONBOARDING_PREVIEW
            .onReceive(NotificationCenter.default.publisher(for: CyclesCard.rest)) { note in
                if let place = note.object as? [String], place.first == "balance", let ago = place.last.flatMap({ Int($0) }) { pointed = days.count - 1 - ago }
            }
            #endif
        }
        /// The balance at the end of the day, what went out and what was paid in.
        private func said(_ index: Int) -> [(title: String, value: String)] {
            let day = days[index], end = index + 1 < days.count ? days[index + 1].date : chart.domain.upperBound
            guard let spent = day.spent else { return [(text.date(day.date, "MM/dd"), ""), (text("No records"), "")] }
            let closing = chart.points.last { $0.at < end }, paid = topUps.filter { $0.at >= day.date && $0.at < end }.reduce(0) { $0 + $1.amount }
            return [(text.date(day.date, "MM/dd"), ""), closing.map { (text("Balance"), format($0.value)) }, (text("Spending"), (day.isEstimated ? "≈ " : "") + format(spent)), paid > 0 ? (text("Topped up"), format(paid)) : nil].compactMap { $0 }
        }
    }
}

/// The latest payments, as far as readings go back.
struct TopUpsCard: View {
    let topUps: [BalanceCourse.TopUp]
    let meter: Meter
    let text: WindowText
    var body: some View {
        OverviewCard {
            VStack(alignment: .leading, spacing: 9) {
                CardTitle(title: text("Top-ups"))
                ForEach(topUps.prefix(5)) { paid in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(text.date(paid.at, "MM/dd HH:mm")).font(.system(size: 12)).foregroundStyle(.secondary)
                        Spacer(minLength: 4)
                        Text("+" + meter.formatted(paid.amount)).font(.system(size: 13, design: .serif))
                        Text(text("Balance") + " " + meter.formatted(paid.balance)).font(.system(size: 11)).foregroundStyle(.secondary).frame(minWidth: 92, alignment: .trailing)
                    }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.8).accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// What this Mac used of a service in a year, for one that was not used lately. Charts of the last days would be empty.
struct PastUseCard: View {
    let title: String
    let detail: String?
    let info: String
    let total: String
    let facts: [SourceUsageCard.Fact]
    let models: [ModelTokens]
    let width: CGFloat
    let text: WindowText
    var body: some View {
        OverviewCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 5) { CardTitle(title: title, detail: detail); InfoButton(text: info) }
                if width >= 480 {
                    HStack(alignment: .top, spacing: 28) { summary.frame(width: min(260, width * 0.36), alignment: .leading); list }
                } else { summary; Divider().opacity(0.6); list }
            }
        }
    }
    private var summary: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(total).font(.system(size: 28, design: .serif)).monospacedDigit(); Text(text("Tokens")).font(.system(size: 11)).foregroundStyle(.secondary)
            }.lineLimit(1).accessibilityElement(children: .combine)
            VStack(spacing: 5) {
                ForEach(facts, id: \.title) { fact in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(fact.title).font(.system(size: 11)).foregroundStyle(.secondary); Spacer(minLength: 4); Text(fact.value).font(.system(size: 12, design: .serif)).monospacedDigit()
                    }.lineLimit(1).accessibilityElement(children: .combine)
                }
            }
        }
    }
    private var list: some View { ModelList(models: models, unit: .tokens, ink: { _ in ServiceInk.alone }, text: text).frame(maxWidth: .infinity) }
}
