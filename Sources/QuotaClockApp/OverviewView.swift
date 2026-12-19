import Charts
import SwiftUI
import QuotaCore

/// What needs attention, how every source stands, and where the tokens went.
struct OverviewView: View {
    @ObservedObject var model: SnapshotController
    let sources: [SourcePresentation]
    let now: Date
    @Environment(\.colorScheme) private var scheme
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var active: [SourcePresentation] { sources.filter { model.enabled($0.id) } }
    var body: some View {
        if sources.isEmpty { empty }
        else {
            let tokens = ServiceTokens.lastDays(7, active.map { model.quota($0.id) }, now: now)
            Form {
                if let error = model.error {
                    Section {
                        HStack(alignment: .firstTextBaseline) {
                            Label(t(error), systemImage: "exclamationmark.triangle").textSelection(.enabled)
                            Spacer()
                            Button(t("Done")) { model.error = nil }
                        }
                    }
                }
                Section(t("Needs attention")) {
                    let notices = SourceNotice.all(active)
                    if notices.isEmpty { Text(t("All quotas look fine.")).foregroundStyle(.secondary) }
                    ForEach(notices) { notice in
                        Button { AppNavigator.shared.destination = .source(notice.id) } label: { row(notice).contentShape(Rectangle()) }.buttonStyle(.plain)
                    }
                }
                Section(t("Sources")) {
                    SourceTable(model: model, groups: SourceGroup.grouping(sources), now: now)
                        .listRowInsets(EdgeInsets(top: 8, leading: 14, bottom: 10, trailing: 14))
                }
                if !tokens.isEmpty {
                    Section(t("Tokens, last 7 days")) { TokenChart(services: ServiceTokens.folded(tokens, limit: 3, title: t("Other")), text: t).padding(.vertical, 6) }
                }
            }.formStyle(.grouped)
        }
    }
    private var empty: some View {
        ContentUnavailableView {
            Label(t("No services yet"), systemImage: "gauge.with.needle")
        } description: { Text(t("Add a service to see its quota here, in the menu bar and in widgets.")) } actions: {
            Button(t("Add Service") + "…") { AppNavigator.shared.addService() }.buttonStyle(.borderedProminent)
        }
    }
    private func amount(_ window: QuotaWindowPresentation, of source: SourcePresentation) -> some View {
        // "Weekly quota · 12% remaining" in the word order of each language, with only the figure coloured.
        let name = t.window(window, of: source), gone = window.remaining < 0.5
        let value = gone ? t("used up") : QuotaFormat.percentage(window.remaining)
        var line = AttributedString(gone ? name + " · " + value : t("%1$@ · %2$@ remaining", name, value))
        if let range = line.range(of: value, options: .backwards) {
            line[range].foregroundColor = window.tone.color(scheme) ?? .primary; line[range].font = .system(size: 12, weight: .medium)
        }
        return Text(line).lineLimit(1)
    }
    private func row(_ notice: SourceNotice) -> some View {
        let source = notice.source
        var reset: Date?
        if case .low(let windows) = notice.kind { reset = windows.first?.resetAt } else if case .runsOutEarly(let window, _) = notice.kind { reset = window.resetAt }
        return HStack(spacing: 10) {
            ServiceMark(familyID: source.familyID).frame(width: 16)
            SourceTitle(source: source).frame(width: 130, alignment: .leading)
            switch notice.kind {
            case .signIn: Text(t("Sign in again to keep reading this quota."))
            case .low(let windows):
                HStack(spacing: 16) { ForEach(windows.prefix(2)) { amount($0, of: source) } }
            case .runsOutEarly(let window, let date):
                Text(t("%1$@ · at this pace runs out around %2$@, %3$@ before it resets", t.window(window, of: source), t.clock(date), window.resetAt.map { QuotaFormat.countdown(to: $0, now: date) } ?? ""))
                    .lineLimit(2).minimumScaleFactor(0.85)
            }
            Spacer(minLength: 8)
            if let reset { Text(t("Resets in %@", QuotaFormat.countdown(to: reset, now: now))).foregroundStyle(.secondary).fixedSize() }
            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
        }.font(.system(size: 12)).accessibilityElement(children: .combine)
    }
}

/// Every source with its two windows, on the left of one shared seven-day axis.
private struct SourceTable: View {
    @ObservedObject var model: SnapshotController
    let groups: [SourceGroup]
    let now: Date
    @State private var hovered: String?
    @Environment(\.colorScheme) private var scheme
    private static let nameWidth: CGFloat = 148, cellWidth: CGFloat = 88, gap: CGFloat = 12, rowHeight: CGFloat = 42, week: TimeInterval = 7 * 86_400
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var days: [Date] { (1...6).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: Calendar.current.startOfDay(for: now)) } }
    private func x(_ date: Date, _ width: CGFloat) -> CGFloat { width * date.timeIntervalSince(now) / Self.week }
    private func markers(_ source: SourcePresentation) -> [ResetMarker] {
        guard model.enabled(source.id) else { return [] }
        return ResetMarker.all(model.quota(source.id), source: source, from: now, to: now.addingTimeInterval(Self.week))
    }
    var body: some View {
        VStack(spacing: 0) {
            header
            ForEach(groups) { group in
                if group.sources.count > 1 {
                    HStack(spacing: 8) { ServiceMark(familyID: group.id).frame(width: 16); Text(group.title).font(.system(size: 14, design: .serif)); Spacer() }
                        .frame(height: 26).background(alignment: .trailing) { track([]) }
                }
                ForEach(group.sources) { row($0, grouped: group.sources.count > 1) }
            }
            legend
        }
    }
    private var header: some View {
        HStack(spacing: Self.gap) {
            Color.clear.frame(width: Self.nameWidth, height: 1)
            ForEach(["5H", "WEEKLY"], id: \.self) { key in
                HStack(spacing: 0) { Text(t(key)).fontWeight(.semibold); Spacer(minLength: 4); Text(t("RESETS")) }.lineLimit(1).minimumScaleFactor(0.7).frame(width: Self.cellWidth)
            }
            GeometryReader { area in
                // Every other day on a narrow axis, where the names would run into each other.
                let step = area.size.width < 280 ? 2 : 1
                ForEach(Array(days.enumerated()).filter { $0.offset % step == 0 }, id: \.offset) { _, day in
                    Text(t.date(day, "E d")).fixedSize().offset(x: x(day, area.size.width) + 4)
                }
            }.frame(height: 14)
        }.font(.system(size: 10)).foregroundStyle(.secondary).padding(.bottom, 4).accessibilityHidden(true)
    }
    private var legend: some View {
        let kinds = Set(groups.flatMap(\.sources).flatMap(markers).map(\.kind))
        return HStack(spacing: 16) {
            ForEach(ResetMarker.Kind.allCases.filter(kinds.contains), id: \.self) { kind in
                HStack(spacing: 5) { mark(kind).foregroundStyle(.primary); Text(t(kind == .long ? "Weekly reset" : kind == .short ? "5-hour reset" : "Reset credit expires")) }
            }
        }.font(.system(size: 10)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .trailing).padding(.top, kinds.isEmpty ? 0 : 8).accessibilityHidden(true)
    }
    private func row(_ source: SourcePresentation, grouped: Bool) -> some View {
        let windows = source.rowWindows
        return Button { AppNavigator.shared.destination = .source(source.id) } label: {
            HStack(spacing: Self.gap) {
                HStack(spacing: 8) {
                    SourceLeading(source: source, grouped: grouped)
                    SourceTitle(source: source, label: source.accountLabel ?? source.rowFamily, grouped: grouped)
                    Spacer(minLength: 0)
                }.frame(width: Self.nameWidth)
                Group {
                    if let note = note(source) { Text(note).font(.system(size: 11)).foregroundStyle(.secondary).frame(width: Self.cellWidth * 2 + Self.gap, alignment: .leading) }
                    else if windows.isEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(source.headline ?? "—").font(.system(size: 16, design: .serif)); Text(t(source.headlineLabel)).font(.system(size: 10)).foregroundStyle(.secondary); Spacer(minLength: 0)
                        }.lineLimit(1).frame(width: Self.cellWidth * 2 + Self.gap)
                    } else if windows.count == 1, windows[0].span == .weekly { Color.clear.frame(width: Self.cellWidth, height: 1); cell(windows[0]) }
                    else { ForEach(windows) { cell($0) }; if windows.count == 1 { Color.clear.frame(width: Self.cellWidth, height: 1) } }
                }.opacity(source.isStale ? 0.6 : 1)
                Spacer(minLength: 0)
            }
            .frame(height: Self.rowHeight).background(alignment: .trailing) { track(markers(source)) }
            .background(Color.primary.opacity(hovered == source.id ? 0.05 : 0), in: RoundedRectangle(cornerRadius: 6).inset(by: -4))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hovered = $0 ? source.id : hovered == source.id ? nil : hovered }
            .accessibilityElement(children: .ignore).accessibilityLabel(summary(source)).accessibilityAddTraits(.isButton)
    }
    /// Words in place of the figures while there are none.
    private func note(_ source: SourcePresentation) -> String? {
        if !model.enabled(source.id) { return t("Paused") }
        if case .signInRequired = source.status { return t("Sign In Required") }
        if case .empty(let reason) = source.status { return t(reason) }
        return nil
    }
    private func summary(_ source: SourcePresentation) -> String {
        var parts = [source.title, source.nickname].compactMap { $0 }
        if let note = note(source) { parts.append(note) }
        else if source.rowWindows.isEmpty { parts.append(t(source.headlineLabel) + " " + (source.headline ?? "—")) }
        else {
            parts += source.rowWindows.map { window in
                t.window(window, of: source) + " " + QuotaFormat.percentage(window.remaining) + (window.resetAt.map { ", " + t("Resets in %@", QuotaFormat.countdown(to: $0, now: now)) } ?? "")
            }
        }
        return parts.joined(separator: ", ")
    }
    private func cell(_ window: QuotaWindowPresentation) -> some View {
        let tint = window.tone.color(scheme)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(QuotaFormat.percentage(window.remaining)).font(.system(size: 16, design: .serif)).monospacedDigit().foregroundStyle(tint ?? .primary).fixedSize()
                Spacer(minLength: 3)
                if let reset = window.resetAt { Text(QuotaFormat.countdown(to: reset, now: now)).font(.system(size: 10)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8) }
            }
            QuotaBar(remaining: window.remaining, tint: tint)
        }.frame(width: Self.cellWidth)
    }
    @ViewBuilder private func mark(_ kind: ResetMarker.Kind) -> some View {
        switch kind {
        case .long: Circle().fill(Color.primary.opacity(0.85)).frame(width: 8, height: 8)
        case .short: Circle().fill(Color(nsColor: .windowBackgroundColor)).overlay(Circle().strokeBorder(Color.primary.opacity(0.7), lineWidth: 1.5)).frame(width: 7, height: 7)
        case .credit: Image(systemName: "ticket").font(.system(size: 10)).padding(2).background(Color(nsColor: .windowBackgroundColor), in: Capsule())
        }
    }
    private func track(_ markers: [ResetMarker]) -> some View {
        GeometryReader { outer in
            let width = max(0, outer.size.width - Self.nameWidth - (Self.cellWidth + Self.gap) * 2 - Self.gap)
            ZStack(alignment: .leading) {
                Color.clear
                ForEach(days, id: \.self) { day in Rectangle().fill(Color.primary.opacity(0.08)).frame(width: 1).offset(x: x(day, width)) }
                if !markers.isEmpty { Rectangle().fill(Color.primary.opacity(0.16)).frame(height: 1) }
                ForEach(Array(markers.enumerated()), id: \.offset) { _, marker in
                    mark(marker.kind).frame(width: 18).contentShape(Rectangle()).offset(x: x(marker.date, width) - 9)
                        .help(t(marker.kind == .long ? "Weekly reset" : marker.kind == .short ? "5-hour reset" : "Reset credit expires") + " · " + t.clock(marker.date))
                }
            }.frame(width: width, height: outer.size.height).frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

/// Grey steps instead of hues: in QuotaClock colour only ever means "running low".
private struct TokenChart: View {
    let services: [ServiceTokens]
    let text: WindowText
    @State private var pointed: Date?
    @Environment(\.colorScheme) private var scheme
    private static let height: CGFloat = 150
    private struct Segment: Identifiable { let service: Int, day: Date, from: Double, to: Double; var id: String { "\(service)-\(day.timeIntervalSince1970)" } }
    private func ink(_ index: Int) -> Color { Color(white: (scheme == .dark ? [0.88, 0.52, 0.34] : [0.24, 0.62, 0.78])[min(index, 2)]) }
    private var top: Double { services[0].days.indices.map { day in services.reduce(0) { $0 + Double($1.days[day].tokens) } }.max() ?? 1 }
    /// Stacked by hand, so a clear line separates the services whatever lies behind the chart.
    private var segments: [Segment] {
        let line = top * 2 / Double(Self.height - 20)
        return services[0].days.indices.flatMap { day -> [Segment] in
            var base = 0.0
            return services.enumerated().compactMap { index, service in
                let tokens = Double(service.days[day].tokens)
                guard tokens > 0 else { return nil }
                defer { base += tokens }
                let covered = services[(index + 1)...].contains { $0.days[day].tokens > 0 }
                return Segment(service: index, day: service.days[day].date, from: base, to: max(base + tokens * 0.2, base + tokens - (covered ? line : 0)))
            }
        }
    }
    var body: some View {
        HStack(alignment: .top, spacing: 28) {
            Chart(segments) { segment in
                BarMark(x: .value("Day", segment.day, unit: .day), yStart: .value("From", segment.from), yEnd: .value("To", segment.to), width: .fixed(22))
                    .foregroundStyle(ink(segment.service)).cornerRadius(3)
                    .opacity(pointed == nil || pointed == segment.day ? 1 : 0.45)
                    .accessibilityLabel(text.date(segment.day, "MM/dd") + " " + services[segment.service].title)
                    .accessibilityValue(text.tokens(services[segment.service].days.first { $0.date == segment.day }?.tokens ?? 0))
            }
            .chartLegend(.hidden)
            .chartXAxis { AxisMarks(values: .stride(by: .day)) { value in AxisValueLabel(centered: true) { if let day = value.as(Date.self) { Text(text.date(day, "MM/dd")) } } } }
            .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(Color.primary.opacity(0.12))
                AxisValueLabel { if let tokens = value.as(Double.self) { Text(text.tokens(Int64(tokens))) } }
            } }
            .chartOverlay { proxy in
                GeometryReader { area in
                    Rectangle().fill(.clear).contentShape(Rectangle()).onContinuousHover { phase in
                        guard case .active(let point) = phase, let plot = proxy.plotFrame, let date: Date = proxy.value(atX: point.x - area[plot].minX) else { pointed = nil; return }
                        let day = Calendar.current.startOfDay(for: date)
                        pointed = services[0].days.contains { $0.date == day } ? day : nil
                    }
                }
            }
            .frame(height: Self.height)
            // The figures beside the chart describe the day under the pointer, or the whole week.
            VStack(alignment: .leading, spacing: 10) {
                total(pointed.map { text.date($0, "MM/dd") } ?? text("Total"), services.reduce(0) { $0 + value($1) }, ink: nil)
                Divider()
                ForEach(Array(services.enumerated()), id: \.element.id) { index, service in total(service.title, value(service), ink: ink(index)) }
            }.frame(width: 150)
        }
    }
    private func value(_ service: ServiceTokens) -> Int64 {
        guard let pointed else { return service.total }
        return service.days.first { $0.date == pointed }?.tokens ?? 0
    }
    private func total(_ name: String, _ tokens: Int64, ink: Color?) -> some View {
        HStack(spacing: 6) {
            if let ink { RoundedRectangle(cornerRadius: 2).fill(ink).frame(width: 9, height: 9).accessibilityHidden(true) }
            Text(name).font(.system(size: 12)).foregroundStyle(ink == nil ? .secondary : .primary).lineLimit(1); Spacer(minLength: 4)
            Text(text.tokens(tokens)).font(.system(size: ink == nil ? 20 : 14, design: .serif)).monospacedDigit()
        }.accessibilityElement(children: .combine)
    }
}
