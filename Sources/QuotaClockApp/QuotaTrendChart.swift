import Charts
import SwiftUI
import QuotaCore

/// The recorded course of a window or balance, with pickers for which one and how far back.
struct QuotaTrendView: View {
    let source: SourcePresentation
    let provider: ProviderQuota
    let history: QuotaHistory?
    let now: Date
    let text: WindowText
    @State private var meterID: String?
    @State private var range: QuotaChart.Range?
    private var windows: [QuotaWindowPresentation] { source.rowWindows + source.windows.filter { window in !source.rowWindows.contains { $0.id == window.id } } }
    private var balance: Meter? { windows.isEmpty ? provider.primaryMeter.flatMap { [.balance, .credits].contains($0.kind) ? $0 : nil } : nil }
    static func available(_ source: SourcePresentation, _ provider: ProviderQuota) -> Bool {
        !source.windows.isEmpty || provider.primaryMeter.map { [.balance, .credits].contains($0.kind) } ?? false
    }
    var body: some View {
        let window = windows.first { $0.id == meterID } ?? source.tightestWindow
        // A window that has not begun has no course of its own yet, only the ones before it.
        let ranges = window?.resetAt != nil && window?.notStarted == false ? QuotaChart.Range.allCases : [.day, .week, .month]
        let range = self.range.flatMap { ranges.contains($0) ? $0 : nil } ?? (window == nil ? .week : ranges[0])
        VStack(alignment: .leading, spacing: 14) {
            // Where the labels are too long for the window, the periods move into a menu.
            ViewThatFits(in: .horizontal) {
                HStack { quotaPicker(window); Spacer(minLength: 10); rangePicker(ranges, range).pickerStyle(.segmented) }
                HStack { quotaPicker(window); Spacer(minLength: 10); rangePicker(ranges, range).pickerStyle(.menu) }
            }
            if let history {
                let readAt = source.updatedAt ?? now
                if let window {
                    QuotaTrendChart(chart: QuotaChart(history: history, window: window, range: range, readAt: readAt, now: now), now: now, text: text,
                                    scale: 0...100, format: QuotaFormat.percentage)
                } else if let balance {
                    let value = NSDecimalNumber(decimal: balance.value).doubleValue
                    let chart = QuotaChart(history: history, balance: balance.id, value: value, range: range, readAt: readAt, now: now)
                    let top = max(chart.points.map(\.value).max() ?? 0, value, 1)
                    QuotaTrendChart(chart: chart, now: now, text: text, scale: 0...(top * 1.15)) { number in
                        var shown = balance; shown.value = Decimal((number * 100).rounded() / 100)
                        return shown.formattedValue
                    }
                }
            } else { Color.clear.frame(height: QuotaTrendChart.height) }
        }
        // Starts with the quota that holds the source back, and stays there while figures change.
        .onAppear { if meterID == nil { meterID = source.tightestWindow?.id } }
    }
    @ViewBuilder private func quotaPicker(_ window: QuotaWindowPresentation?) -> some View {
        if windows.count > 1, let window {
            let picker = Picker(text("Quota"), selection: Binding(get: { window.id }, set: { meterID = $0 })) {
                ForEach(windows) { Text(windows.count > 2 ? text.window($0, of: source) : text($0.span == .weekly ? "WEEKLY" : $0.span == .fiveHour ? "5H" : $0.name)).tag($0.id) }
            }.labelsHidden().fixedSize()
            if windows.count > 2 { picker } else { picker.pickerStyle(.segmented) }
        }
    }
    private func rangePicker(_ ranges: [QuotaChart.Range], _ range: QuotaChart.Range) -> some View {
        Picker(text("Range"), selection: Binding(get: { range }, set: { self.range = $0 })) {
            ForEach(ranges, id: \.self) { Text(text($0 == .window ? "This window" : $0 == .day ? "24 hours" : $0 == .week ? "7 days" : "30 days")).tag($0) }
        }.labelsHidden().fixedSize()
    }
}

/// Recorded readings as a solid line, the projection to the next reset as a dashed one.
private struct QuotaTrendChart: View {
    static let height: CGFloat = 170
    let chart: QuotaChart
    let now: Date
    let text: WindowText
    let scale: ClosedRange<Double>
    let format: (Double) -> String
    @State private var pointed: QuotaChart.Point?
    private var span: TimeInterval { chart.domain.upperBound.timeIntervalSince(chart.domain.lowerBound) }
    private var percentage: Bool { scale.upperBound == 100 }
    private var current: QuotaChart.Point? { chart.points.last }
    /// Room for the last figure to the right of the line when the time axis ends now.
    private var shownDomain: ClosedRange<Date> {
        guard chart.domain.upperBound.timeIntervalSince(now) <= span * 0.05 else { return chart.domain }
        let room = percentage ? 0.07 : 0.02 * Double(max(4, current.map { format($0.value).count } ?? 4))
        return chart.domain.lowerBound...chart.domain.upperBound.addingTimeInterval(span * room)
    }
    private var ticks: AxisMarkValues {
        switch span {
        case ...(6 * 3_600): .stride(by: .hour)
        case ...(2 * 86_400): .stride(by: .hour, count: 4)
        case ...(8 * 86_400): .stride(by: .day)
        default: .stride(by: .day, count: 5)
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Chart { content }
                .chartXScale(domain: shownDomain).chartYScale(domain: scale)
                .chartYAxis { AxisMarks(position: .leading, values: percentage ? .stride(by: 25) : .automatic(desiredCount: 4)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(Color.primary.opacity(0.12))
                    AxisValueLabel { if let number = value.as(Double.self), !percentage || Int(number) % 50 == 0 { Text(format(number)) } }
                } }
                .chartXAxis { AxisMarks(values: ticks) { value in
                    AxisValueLabel { if let date = value.as(Date.self) { Text(text.date(date, span <= 2 * 86_400 ? "HH:mm" : "MM/dd")) } }
                } }
                .chartOverlay { proxy in
                    GeometryReader { area in
                        Rectangle().fill(.clear).contentShape(Rectangle()).onContinuousHover { phase in
                            guard case .active(let location) = phase, let plot = proxy.plotFrame, let date: Date = proxy.value(atX: location.x - area[plot].minX) else { pointed = nil; return }
                            pointed = chart.nearest(to: date)
                        }
                    }
                }
                .overlay { if chart.points.count < 2 { Text(text("No readings in this period yet.")).font(.system(size: 12)).foregroundStyle(.secondary) } }
                .frame(height: Self.height)
            HStack(spacing: 14) {
                if let end = chart.projection {
                    HStack(spacing: 5) {
                        Dash().stroke(Color.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).frame(width: 20, height: 1)
                        Text(text("At the current pace") + " · " + (end.runsOut ? text("Runs out around %@", text.clock(end.date)) : text("About %@ left at reset", format(end.value))))
                    }
                }
                Spacer()
                if let first = chart.recordedSince {
                    if first > chart.domain.lowerBound { Text(text("Recorded since %@", text.date(first, "MM/dd HH:mm"))) }
                } else { Text(text("Recording starts with the next reading.")) }
            }.font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }
    @ChartContentBuilder private var content: some ChartContent {
        ForEach(chart.points) { point in
            AreaMark(x: .value("Time", point.at), yStart: .value("Base", scale.lowerBound), yEnd: .value("Left", point.value), series: .value("Line", "area \(point.segment)"))
                .foregroundStyle(Color.primary.opacity(0.07)).accessibilityHidden(true)
            LineMark(x: .value("Time", point.at), y: .value("Left", point.value), series: .value("Line", "line \(point.segment)"))
                .foregroundStyle(Color.primary.opacity(0.85)).lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .accessibilityLabel(text.clock(point.at)).accessibilityValue(format(point.value))
        }
        if let end = chart.projection, let current {
            ForEach([current, QuotaChart.Point(at: end.date, value: end.value, segment: 0)]) { point in
                LineMark(x: .value("Time", point.at), y: .value("Left", point.value), series: .value("Line", "projection"))
                    .foregroundStyle(Color.secondary).lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 4])).accessibilityHidden(true)
            }
            PointMark(x: .value("Time", end.date), y: .value("Left", end.value)).symbolSize(26).foregroundStyle(Color.secondary).accessibilityHidden(true)
        }
        if let current {
            // A figure close to zero would touch the dates below the axis.
            let beside = chart.projection == nil && current.value > scale.upperBound * 0.08
            PointMark(x: .value("Time", current.at), y: .value("Left", current.value)).symbolSize(60).foregroundStyle(Color.primary)
                .annotation(position: beside ? .trailing : .topTrailing, spacing: beside ? 6 : 3, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                    Text(format(current.value)).font(.system(size: 14, design: .serif)).fixedSize().opacity(pointed == nil ? 1 : 0)
                }.accessibilityHidden(true)
        }
        if let pointed {
            RuleMark(x: .value("Time", pointed.at)).foregroundStyle(Color.primary.opacity(0.25)).lineStyle(StrokeStyle(lineWidth: 1))
                .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                    HStack(spacing: 6) {
                        Text(format(pointed.value)).font(.system(size: 13, design: .serif)); Text(text.clock(pointed.at)).font(.system(size: 10)).foregroundStyle(.secondary)
                    }.monospacedDigit().padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 6)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.12)))
                }.accessibilityHidden(true)
            PointMark(x: .value("Time", pointed.at), y: .value("Left", pointed.value)).symbolSize(44).foregroundStyle(Color.primary).accessibilityHidden(true)
        }
    }
    private struct Dash: Shape { func path(in rect: CGRect) -> Path { Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) } } }
}
