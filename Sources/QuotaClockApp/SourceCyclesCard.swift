import SwiftUI
import QuotaCore

/// The course of one turn of a quota, over a list of the latest turns to choose from.
/// A balance, or a quota that names no period, has no turns and shows its last days instead.
struct SourceCyclesCard: View {
    let source: SourcePresentation
    let provider: ProviderQuota
    /// Nil until it has been read.
    let history: QuotaHistory?
    /// Window → its turns, those of five hours included.
    let turns: [String: [QuotaCycle]]
    let usage: (QuotaCycle, CycleLane) -> CycleUsage?
    let cause: (QuotaCycle, CycleLane) -> QuotaCycle.Cause?
    let unit: UsageUnit
    let width: CGFloat
    let now: Date
    let text: WindowText
    @State private var meterID: String?
    @State private var chosen: Date?
    @State private var range = QuotaChart.Range.week
    @State private var unfolded = false
    private static let few = 4, most = 20

    private struct Turn: Identifiable { let cycle: QuotaCycle, usage: CycleUsage?; var id: Date { cycle.id } }

    static func available(_ source: SourcePresentation, _ provider: ProviderQuota) -> Bool { !source.windows.isEmpty || balance(source, provider) != nil }
    private static func balance(_ source: SourcePresentation, _ provider: ProviderQuota) -> Meter? {
        source.windows.isEmpty ? provider.primaryMeter.flatMap { [.balance, .credits].contains($0.kind) ? $0 : nil } : nil
    }
    private var windows: [QuotaWindowPresentation] { source.rowWindows + source.windows.filter { window in !source.rowWindows.contains { $0.id == window.id } } }

    var body: some View {
        let window = windows.first { $0.id == meterID } ?? source.pools.first?.weekly ?? source.tightestWindow
        let lane = window.flatMap { window in CycleLane.lanes(of: source, turns: turns).first { $0.window?.id == window.id } }
        let cycles = Array((window.flatMap { turns[$0.id] } ?? []).suffix(Self.most).reversed())
        OverviewCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    CardTitle(title: text(window != nil ? "Cycles" : "Trend"))
                    if !cycles.isEmpty { InfoButton(text: text("What was left of the quota during a cycle. Dotted stretches have no records. Costs are estimated from the logs on this Mac with public API rates.")) }
                    Spacer(minLength: 8)
                    if let window { quotas(window) }
                    if cycles.isEmpty, history != nil { ChoicePills(choices: [(.day, text("24 hours")), (.week, text("7 days")), (.month, text("30 days"))], selection: $range) }
                }
                if let window, let cycle = cycles.first(where: { $0.id == chosen }) ?? cycles.first {
                    let chart = QuotaChart(cycle, of: window, now: now)
                    QuotaCurve(chart: chart, width: width - 28, text: text, scale: 0...100, format: QuotaFormat.percentage)
                    line { about(cycle, chart, lane) }
                    list(cycles.prefix(unfolded ? Self.most : Self.few).map { cycle in Turn(cycle: cycle, usage: lane.flatMap { usage(cycle, $0) }) }, of: window, chosen: cycle.id, more: cycles.count - Self.few)
                } else if let history {
                    let shown = recent(history, window)
                    if let shown { QuotaCurve(chart: shown.chart, width: width - 28, text: text, scale: 0...shown.top, format: shown.format) }
                    line {
                        if let first = shown?.chart.recordedSince { if first > shown?.chart.domain.lowerBound ?? first { Text(text("Recorded since %@", text.date(first, "MM/dd HH:mm"))) } }
                        else { Text(text("Recording starts with the next reading.")) }
                    }
                } else { Color.clear.frame(height: QuotaCurve.height + 24) }
            }
        }
    }
    private func line<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 6) { content() }.font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 16, maxHeight: 16, alignment: .leading)
    }
    @ViewBuilder private func quotas(_ window: QuotaWindowPresentation) -> some View {
        let selection = Binding(get: { window.id }, set: { meterID = $0; chosen = nil; unfolded = false })
        if windows.count == 2 { ChoicePills(choices: windows.map { ($0.id, text($0.span == .weekly ? "WEEKLY" : $0.span == .fiveHour ? "5H" : $0.name)) }, selection: selection) }
        else if windows.count > 2 {
            Picker(text("Quota"), selection: selection) { ForEach(windows) { Text(text.window($0, of: source)).tag($0.id) } }.labelsHidden().controlSize(.small).fixedSize()
        }
    }
    private func recent(_ history: QuotaHistory, _ window: QuotaWindowPresentation?) -> (chart: QuotaChart, top: Double, format: (Double) -> String)? {
        let readAt = source.updatedAt ?? now
        if let window { return (QuotaChart(history: history, window: window, range: range, readAt: readAt, now: now), 100, QuotaFormat.percentage) }
        guard let balance = Self.balance(source, provider) else { return nil }
        let value = NSDecimalNumber(decimal: balance.value).doubleValue
        let chart = QuotaChart(history: history, balance: balance.id, value: value, range: range, readAt: readAt, now: now)
        return (chart, max(chart.points.map(\.value).max() ?? 0, value, 1) * 1.15, { number in
            var shown = balance; shown.value = Decimal((number * 100).rounded() / 100)
            return shown.formattedValue
        })
    }

    /// Where it is heading, or from when to when it lasted, and what was special about it.
    @ViewBuilder private func about(_ cycle: QuotaCycle, _ chart: QuotaChart, _ lane: CycleLane?) -> some View {
        let notes = text.notes(on: cycle, lane.flatMap { cause(cycle, $0) }, service: source.title)
        if let end = chart.projection {
            Dash().stroke(Color.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).frame(width: 20, height: 1).accessibilityHidden(true)
            Text(text("At the current pace") + " · " + (end.runsOut ? text("Runs out around %@", text.clock(end.date)) : text("About %@ left at reset", QuotaFormat.percentage(end.value))))
        }
        let said = ((chart.projection == nil ? [span(cycle)] : []) + notes).joined(separator: " · ")
        if !said.isEmpty { Text((chart.projection == nil ? "" : "· ") + said).truncationMode(.tail).help(said) }
    }
    private struct Dash: Shape { func path(in rect: CGRect) -> Path { Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) } } }

    // MARK: Turns

    private enum Figure { case used, cost, tokens, other
        var width: CGFloat { switch self { case .used: 46; case .cost: 72; case .tokens, .other: 80 } }
        var title: String { switch self { case .used: "Used"; case .cost: "API equivalent"; case .tokens: "Tokens on this Mac"; case .other: "Other devices" } }
    }
    private func list(_ turns: [Turn], of window: QuotaWindowPresentation, chosen: Date, more: Int) -> some View {
        // Without logs on this Mac there is nothing to say about tokens and costs.
        let local: [Figure] = turns.contains { $0.usage != nil } ? (unit == .cost ? [.cost, .tokens] : [.tokens, .cost]) : []
        let figures = [.used] + local + (turns.contains { $0.usage?.other != nil } ? [.other] : [])
        return VStack(spacing: 1) {
            HStack(spacing: 10) {
                Spacer(minLength: 0)
                ForEach(figures, id: \.self) { figure in Text(text(figure.title)).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.65).frame(width: figure.width, alignment: .trailing) }
            }.padding(.horizontal, 8).frame(height: 15).accessibilityHidden(true)
            ForEach(turns) { row($0, figures, short: (window.duration ?? 0) < 2 * 86_400, chosen: $0.id == chosen) }
            if more > 0 {
                Button { unfolded.toggle(); if !unfolded { self.chosen = nil } } label: {
                    HStack(spacing: 4) { Text(unfolded ? text("Show fewer") : text("%d earlier cycles", more)); Image(systemName: unfolded ? "chevron.up" : "chevron.down").font(.system(size: 8, weight: .semibold)) }
                        .font(.system(size: 11)).foregroundStyle(.secondary).padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 24, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }.padding(.horizontal, -8) // The shade of the chosen row reaches out, its text stays in line with the rest.
    }
    private func row(_ turn: Turn, _ figures: [Figure], short: Bool, chosen: Bool) -> some View {
        let used = min(100, max(0, 100 - turn.cycle.remaining)), ambiguous = turn.usage?.local?.isAmbiguous == true
        return Button { self.chosen = turn.id } label: {
            HStack(spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(dates(turn.cycle, short: short)).font(.system(size: 12)).monospacedDigit().fixedSize()
                    if let state = state(turn.cycle) { Text(state).font(.system(size: 10.5)).foregroundStyle(.secondary).minimumScaleFactor(0.8) }
                }.lineLimit(1).frame(width: min(210, max(158, (width - 28) * 0.29)), alignment: .leading)
                QuotaBar(remaining: used, tint: .primary.opacity(chosen ? 0.75 : 0.4), height: 4)
                ForEach(figures, id: \.self) { figure in
                    let value = value(figure, turn, used: used)
                    Text(value).font(.system(size: 12.5, design: .serif)).monospacedDigit().foregroundStyle(value == "—" || figure == .other ? .secondary : .primary)
                        .lineLimit(1).minimumScaleFactor(0.75).frame(width: figure.width, alignment: .trailing)
                }
            }
            .padding(.horizontal, 8).frame(height: 27)
            .background(Color.primary.opacity(chosen ? 0.06 : 0), in: RoundedRectangle(cornerRadius: 6, style: .continuous)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(([span(turn.cycle), state(turn.cycle)].compactMap { $0 } + (ambiguous ? [text("Multiple accounts share this reset time.")] : [])).joined(separator: "\n"))
        .accessibilityLabel(([dates(turn.cycle, short: short), state(turn.cycle)] + figures.map { text($0.title) + " " + value($0, turn, used: used) }).compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
    private func value(_ figure: Figure, _ turn: Turn, used: Double) -> String {
        let local = turn.usage?.local.flatMap { $0.isAmbiguous ? nil : $0 }
        return switch figure {
        case .used: QuotaFormat.percentage(used)
        case .cost: local.map { text.cost($0.cost, compact: true) } ?? "—"
        case .tokens: local.map { ($0.isEstimated ? "≈ " : "") + text.tokens($0.tokens) } ?? "—"
        case .other: turn.usage?.other.map { (turn.usage?.otherIsEstimated == true ? "≈ " : "") + text.tokens($0) } ?? "—"
        }
    }
    private func dates(_ cycle: QuotaCycle, short: Bool) -> String {
        short ? text.date(cycle.start, "MM/dd HH:mm") + " – " + text.date(cycle.end, "HH:mm") : text.date(cycle.start, "MM/dd") + " – " + text.date(cycle.end, "MM/dd")
    }
    private func span(_ cycle: QuotaCycle) -> String { text.date(cycle.start, "MM/dd HH:mm") + " – " + text.date(cycle.end, "MM/dd HH:mm") }
    private func state(_ cycle: QuotaCycle) -> String? {
        switch cycle.ending {
        case .running: text("This cycle")
        case .early: text("Reset early")
        case .cut: text("Account changed")
        case .reset: nil
        }
    }
}

// MARK: Curve

/// Recorded readings as a solid line, stretches without records dotted, and what is to be expected dashed.
/// Drawn by hand: every drawing of a Swift Charts view takes over 200 MB of graphics memory for a moment.
struct QuotaCurve: View {
    static let height: CGFloat = 138
    let chart: QuotaChart
    let width: CGFloat
    let text: WindowText
    let scale: ClosedRange<Double>
    let format: (Double) -> String

    /// Where a time and a value are on the drawing.
    fileprivate struct Place {
        let plot: CGRect, domain: ClosedRange<Date>, scale: ClosedRange<Double>
        var span: TimeInterval { domain.upperBound.timeIntervalSince(domain.lowerBound) }
        func x(_ date: Date) -> CGFloat { plot.minX + plot.width * min(1, max(0, date.timeIntervalSince(domain.lowerBound) / span)) }
        func y(_ value: Double) -> CGFloat { plot.maxY - plot.height * min(1, max(0, (value - scale.lowerBound) / (scale.upperBound - scale.lowerBound))) }
        func point(_ point: QuotaChart.Point) -> CGPoint { CGPoint(x: x(point.at), y: y(point.value)) }
    }
    private var levels: [Double] {
        guard scale.upperBound != 100 else { return [0, 50, 100] }
        // Two to four round steps.
        let rough = scale.upperBound / 3, base = pow(10, floor(log10(rough))), step = [1, 2, 5, 10].map { $0 * base }.first { $0 >= rough } ?? rough
        return Array(stride(from: 0, through: scale.upperBound, by: step))
    }
    private var place: Place {
        let small = NSFont.systemFont(ofSize: 10), names = levels.map { Sketch.size(of: format($0), small).width }.max() ?? 0
        // Room for the last figure where the line reaches the right end.
        let last = chart.points.last, share = last.map { $0.at.timeIntervalSince(chart.domain.lowerBound) / chart.domain.upperBound.timeIntervalSince(chart.domain.lowerBound) } ?? 0
        let room = last.map { share > 0.88 ? Sketch.size(of: format($0.value), Sketch.serif(14)).width + 12 : 4 } ?? 4
        return Place(plot: CGRect(x: names + 8, y: 12, width: max(40, width - names - 8 - room), height: Self.height - 12 - 18), domain: chart.domain, scale: scale)
    }
    var body: some View {
        let place = place
        ZStack(alignment: .topLeading) {
            SketchView(sketch: sketch(place)).accessibilityHidden(true)
            if chart.points.isEmpty { Text(text("No readings in this period yet.")).font(.system(size: 12)).foregroundStyle(.secondary).frame(width: width, height: Self.height) }
            Pointer(chart: chart, place: place, width: width, text: text, format: format)
        }
        .frame(width: width, height: Self.height, alignment: .topLeading)
        .accessibilityElement().accessibilityLabel(text("Trend"))
        .accessibilityValue(chart.points.enumerated().filter { $0.offset % max(1, chart.points.count / 8) == 0 || $0.offset == chart.points.count - 1 }.map { text.clock($0.element.at) + " " + format($0.element.value) }.joined(separator: ", "))
    }
    private func sketch(_ place: Place) -> Sketch {
        let sketch = Sketch(size: CGSize(width: width, height: Self.height)), pen = sketch.pen, plot = place.plot
        for level in levels {
            let y = place.y(level)
            pen.stroke(Path { $0.move(to: CGPoint(x: plot.minX, y: y)); $0.addLine(to: CGPoint(x: width, y: y)) }, .primary.opacity(0.09), lineWidth: 0.75)
            pen.draw(Text(format(level)).font(.system(size: 10)).foregroundStyle(.secondary), at: CGPoint(x: plot.minX - 8, y: y), anchor: .trailing)
        }
        for tick in ticks {
            let name = text.date(tick, place.span <= 2 * 86_400 ? "HH:mm" : "MM/dd"), half = Sketch.size(of: name, .systemFont(ofSize: 10)).width / 2, x = place.x(tick)
            if x - half >= plot.minX - 10, x + half <= width { pen.draw(Text(name).font(.system(size: 10)).foregroundStyle(.secondary), at: CGPoint(x: x, y: Self.height - 6)) }
        }
        // One area under all of it, or one for each line where a reset may lie between them.
        let opening = chart.bridges.first { $0.from.segment < 0 }.map { [$0.from] } ?? []
        let parts = chart.bridges.isEmpty ? Dictionary(grouping: chart.points, by: \.segment).sorted { $0.key < $1.key }.map(\.value) : [opening + chart.points]
        for part in parts where part.count > 1 {
            pen.fill(Path { path in
                path.move(to: CGPoint(x: place.x(part[0].at), y: plot.maxY)); part.forEach { path.addLine(to: place.point($0)) }
                path.addLine(to: CGPoint(x: place.x(part[part.count - 1].at), y: plot.maxY)); path.closeSubpath()
            }, .primary.opacity(0.06))
        }
        for bridge in chart.bridges {
            pen.stroke(Path { $0.move(to: place.point(bridge.from)); $0.addLine(to: place.point(bridge.to)) }, .primary.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.5, 4]))
        }
        for line in Dictionary(grouping: chart.points, by: \.segment).values where line.count > 1 {
            pen.stroke(Path { path in path.move(to: place.point(line[0])); line.dropFirst().forEach { path.addLine(to: place.point($0)) } }, .primary.opacity(0.85), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        guard let last = chart.points.last else { return sketch }
        let at = place.point(last), size = Sketch.size(of: format(last.value), Sketch.serif(14)), beside = chart.projection == nil
        let label = CGRect(x: min(at.x + 8, width - size.width), y: beside ? min(plot.maxY - size.height, max(0, at.y - size.height / 2)) : max(0, at.y - size.height - 2), width: size.width, height: size.height)
        if let end = chart.projection {
            var behind = pen; behind.clip(to: Path(label.insetBy(dx: -3, dy: 0)), inverse: true)
            let goal = CGPoint(x: place.x(end.date), y: place.y(end.value))
            behind.stroke(Path { $0.move(to: at); $0.addLine(to: goal) }, .primary.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 4]))
            pen.fill(Path(ellipseIn: CGRect(x: goal.x - 2.5, y: goal.y - 2.5, width: 5, height: 5)), .primary.opacity(0.5))
        }
        pen.fill(Path(ellipseIn: CGRect(x: at.x - 4, y: at.y - 4, width: 8, height: 8)), .primary)
        pen.draw(Text(format(last.value)).font(.system(size: 14, design: .serif)), at: CGPoint(x: label.minX, y: label.midY), anchor: .leading)
        return sketch
    }
    private var ticks: [Date] {
        let calendar = Calendar.current, span = chart.domain.upperBound.timeIntervalSince(chart.domain.lowerBound), days = span / 86_400
        let (unit, step): (Calendar.Component, Int) = days <= 0.25 ? (.hour, 1) : days <= 2 ? (.hour, 4) : days <= 8 ? (.day, 1) : (.day, max(5, Int((days / 7).rounded(.up))))
        let start = calendar.startOfDay(for: chart.domain.lowerBound)
        return (0...200).lazy.compactMap { calendar.date(byAdding: unit, value: $0 * step, to: start) }.prefix { $0 <= chart.domain.upperBound }.filter { $0 >= chart.domain.lowerBound }
    }

    /// The only part that follows the pointer, so that moving it draws no line again.
    private struct Pointer: View {
        let chart: QuotaChart, place: Place, width: CGFloat, text: WindowText, format: (Double) -> String
        @State private var pointed: QuotaChart.Point?
        var body: some View {
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
                    guard case .active(let at) = phase, place.plot.width > 0 else { pointed = nil; return }
                    let next = chart.nearest(to: place.domain.lowerBound.addingTimeInterval((at.x - place.plot.minX) / place.plot.width * place.span))
                    if next != pointed { pointed = next }
                }
                if let pointed {
                    let at = place.point(pointed), value = format(pointed.value), time = text.clock(pointed.at)
                    let room = Sketch.size(of: value, Sketch.serif(13)).width + Sketch.size(of: time, .systemFont(ofSize: 10)).width + 26
                    Rectangle().fill(Color.primary.opacity(0.25)).frame(width: 1, height: place.plot.height).offset(x: at.x - 0.5, y: place.plot.minY)
                    Circle().fill(Color.primary).frame(width: 7, height: 7).offset(x: at.x - 3.5, y: at.y - 3.5)
                    HStack(spacing: 6) { Text(value).font(.system(size: 13, design: .serif)); Text(time).font(.system(size: 10)).foregroundStyle(.secondary) }
                        .monospacedDigit().fixedSize().padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.12)))
                        // Away from the line, on whichever side of it there is room.
                        .offset(x: min(max(0, at.x - room / 2), width - room), y: at.y > 48 ? 8 : place.plot.maxY - 30)
                }
            }.accessibilityHidden(true)
            #if ONBOARDING_PREVIEW
            .onReceive(NotificationCenter.default.publisher(for: CyclesCard.rest)) { note in
                guard let place = note.object as? [String], place.first == "curve", let share = place.last.flatMap({ Double($0) }) else { return }
                pointed = chart.points.isEmpty ? nil : chart.points[min(chart.points.count - 1, Int(Double(chart.points.count) * share))]
            }
            #endif
        }
    }
}
