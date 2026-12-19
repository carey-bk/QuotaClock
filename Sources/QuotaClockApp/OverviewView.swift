import Charts
import SwiftUI
import QuotaCore

/// Bento-style Overview dashboard: KPI strip, prioritized alert banner, grouped source cards,
/// and side-by-side 7-day reset schedule + token usage analytics.
struct OverviewView: View {
    @ObservedObject var model: SnapshotController
    let sources: [SourcePresentation]
    let now: Date
    @State private var filter: OverviewDashboard.Filter = .all
    @Environment(\.colorScheme) private var scheme
    private var t: WindowText { WindowText(language: model.preferences.language) }

    var body: some View {
        if sources.isEmpty {
            empty
        } else {
            let quotas = Dictionary(uniqueKeysWithValues: sources.map { ($0.id, model.quota($0.id)) })
            let enabled = Set(sources.filter { model.enabled($0.id) }.map(\.id))
            let switchable = Set(model.accounts.filter {
                $0.providerID == "codex" && $0.identityKey != model.currentCodexIdentity &&
                $0.switchOption(currentIdentity: model.currentCodexIdentity).canSwitch
            }.map(\.sourceID))
            let dashboard = OverviewDashboard(
                sources: sources,
                quotas: quotas,
                enabled: enabled,
                switchableCodexIDs: switchable,
                now: now
            )
            let activeFilter: OverviewDashboard.Filter = (filter == .codex && !dashboard.hasCodexPool) ? .all : filter
            let sections = dashboard.sections(for: activeFilter)
            let foldedTokens = ServiceTokens.folded(dashboard.tokens, limit: 3, title: t("Other"))

            GeometryReader { area in
                let contentWidth = max(320, area.size.width - 44)
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            if let error = model.error {
                                DashboardCard(padding: 12) {
                                    HStack(alignment: .firstTextBaseline) {
                                        Label(t(error), systemImage: "exclamationmark.triangle").textSelection(.enabled)
                                        Spacer()
                                        Button(t("Done")) { model.error = nil }
                                    }
                                    .font(.system(size: 12))
                                }
                            }

                            topBar(dashboard: dashboard, activeFilter: activeFilter)

                            DashboardKPIStrip(
                                dashboard: dashboard,
                                now: now,
                                width: contentWidth,
                                text: t,
                                filter: $filter,
                                openSource: openSource,
                                scrollToTokens: {
                                    withAnimation(.easeInOut(duration: 0.25)) {
                                        proxy.scrollTo("overview-token-chart", anchor: .bottom)
                                    }
                                }
                            )

                        if activeFilter != .codex, !dashboard.notices.isEmpty {
                            DashboardAlertBanner(dashboard: dashboard, now: now, text: t, openSource: openSource)
                        }

                        if sections.isEmpty {
                            DashboardCard(padding: 20) {
                                HStack {
                                    Text(t("No matching sources.")).font(.system(size: 13)).foregroundStyle(.secondary)
                                    Spacer()
                                    Button(t("Show All")) { filter = .all }
                                }
                            }
                        } else {
                            if !sections.subscriptionSources.isEmpty {
                                sectionHeading(t("Subscriptions & quotas"))
                                let subCols = Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
                                                    count: contentWidth >= 560 && sections.subscriptionSources.count > 1 ? 2 : 1)
                                LazyVGrid(columns: subCols, spacing: 12) {
                                    ForEach(sections.subscriptionSources) { source in
                                        SubscriptionQuotaCard(
                                            source: source,
                                            provider: model.quota(source.id),
                                            enabled: model.enabled(source.id),
                                            now: now,
                                            text: t,
                                            openSource: { openSource(source.id) }
                                        )
                                    }
                                }
                            }

                            if !sections.codexPool.isEmpty {
                                sectionHeading(t("Codex accounts"))
                                CodexPoolCard(
                                    model: model,
                                    sources: sections.codexPool,
                                    recommended: dashboard.summary.recommendedCodex,
                                    now: now,
                                    text: t,
                                    openSource: openSource
                                )
                            }

                            if !sections.balanceSources.isEmpty {
                                sectionHeading(t("Usage & balances"))
                                let balCols = Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
                                                    count: contentWidth >= 560 && sections.balanceSources.count > 1 ? 2 : 1)
                                LazyVGrid(columns: balCols, spacing: 12) {
                                    ForEach(sections.balanceSources) { source in
                                        BalanceSourceCard(
                                            source: source,
                                            provider: model.quota(source.id),
                                            enabled: model.enabled(source.id),
                                            now: now,
                                            text: t,
                                            openSource: { openSource(source.id) }
                                        )
                                    }
                                }
                            }
                        }

                        if !dashboard.upcomingResets.isEmpty || !foldedTokens.isEmpty {
                            bottomAnalytics(dashboard: dashboard, foldedTokens: foldedTokens, contentWidth: contentWidth)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 16)
                    }
                }
            }
        }
    }

    private func openSource(_ id: String) {
        AppNavigator.shared.destination = .source(id)
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.top, 2)
    }

    private func topBar(dashboard: OverviewDashboard, activeFilter: OverviewDashboard.Filter) -> some View {
        HStack(spacing: 10) {
            if let updated = dashboard.summary.lastUpdated {
                HStack(spacing: 6) {
                    Circle().fill(QuotaClockColors.accent).frame(width: 6, height: 6)
                    Text(t("Updated %@", t.ago(updated, now: now)))
                        .font(.system(size: 11.5)).foregroundStyle(.secondary)
                }
            }
            Spacer()
            HStack(spacing: 4) {
                filterPill(.all, label: t("All"), count: nil, active: activeFilter)
                filterPill(.attention, label: t("Attention"), count: dashboard.summary.attentionCount > 0 ? dashboard.summary.attentionCount : nil, active: activeFilter)
                if dashboard.hasCodexPool {
                    filterPill(.codex, label: "Codex", count: nil, active: activeFilter)
                }
            }
        }
    }

    private func filterPill(_ value: OverviewDashboard.Filter, label: String, count: Int?, active: OverviewDashboard.Filter) -> some View {
        let selected = active == value
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) { filter = value }
        } label: {
            HStack(spacing: 4) {
                Text(label)
                if let count {
                    Text("\(count)").font(.system(size: 10, weight: .semibold)).monospacedDigit()
                        .padding(.horizontal, 5).padding(.vertical, 0.5)
                        .background(selected ? Color.primary.opacity(0.12) : Color.primary.opacity(0.08), in: Capsule())
                }
            }
            .font(.system(size: 11.5, weight: selected ? .semibold : .regular))
            .foregroundStyle(selected ? .primary : .secondary)
            .padding(.horizontal, 10).padding(.vertical, 4.5)
            .background(selected ? QuotaClockColors.accentSelectedBackground : Color.primary.opacity(0.04), in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? QuotaClockColors.accentBorder : Color.clear, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private func bottomAnalytics(dashboard: OverviewDashboard, foldedTokens: [ServiceTokens], contentWidth: CGFloat) -> some View {
        let showBoth = !dashboard.upcomingResets.isEmpty && !foldedTokens.isEmpty
        if showBoth && contentWidth >= 640 {
            HStack(alignment: .top, spacing: 12) {
                UpcomingResetsCard(resets: dashboard.upcomingResets, now: now, text: t, openSource: openSource)
                    .frame(maxWidth: contentWidth * 0.45)
                tokenSection(foldedTokens, compact: contentWidth < 860)
                    .frame(maxWidth: .infinity)
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(spacing: 12) {
                if !dashboard.upcomingResets.isEmpty {
                    UpcomingResetsCard(resets: dashboard.upcomingResets, now: now, text: t, openSource: openSource)
                }
                if !foldedTokens.isEmpty {
                    tokenSection(foldedTokens, compact: false)
                }
            }
        }
    }

    private func tokenSection(_ foldedTokens: [ServiceTokens], compact: Bool) -> some View {
        DashboardCard(padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                Text(t("Tokens, last 7 days")).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                TokenChart(services: foldedTokens, text: t, compact: compact)
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .id("overview-token-chart")
    }

    private var empty: some View {
        ContentUnavailableView {
            Label(t("No services yet"), systemImage: "gauge.with.needle")
        } description: { Text(t("Add a service to see its quota here, in the menu bar and in widgets.")) } actions: {
            Button(t("Add Service") + "…") { AppNavigator.shared.addService() }.buttonStyle(.borderedProminent)
        }
    }
}

/// Grey steps instead of hues: in QuotaClock colour only ever means "running low".
private struct TokenChart: View {
    let services: [ServiceTokens]
    let text: WindowText
    var compact = false
    @State private var pointed: Date?
    @Environment(\.colorScheme) private var scheme
    private static let height: CGFloat = 148
    private struct Segment: Identifiable { let service: Int, day: Date, from: Double, to: Double; var id: String { "\(service)-\(day.timeIntervalSince1970)" } }
    private func ink(_ index: Int) -> Color { Color(white: (scheme == .dark ? [0.88, 0.56, 0.34] : [0.22, 0.56, 0.76])[min(index, 2)]) }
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
        if compact {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(pointed.map { text.date($0, "MM/dd") } ?? text("Total"))
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                        Text(text.tokens(services.reduce(0) { $0 + value($1) }))
                            .font(.system(size: 18, design: .serif)).monospacedDigit().fixedSize()
                    }
                    Spacer(minLength: 4)
                    HStack(spacing: 10) {
                        ForEach(Array(services.enumerated()), id: \.element.id) { index, service in
                            HStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 2).fill(ink(index)).frame(width: 8, height: 8).accessibilityHidden(true)
                                Text(service.title).font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(1)
                                Text(text.tokens(value(service))).font(.system(size: 11.5, design: .serif)).monospacedDigit().fixedSize()
                            }
                        }
                    }
                }
                chartView(barWidth: 18, xFormat: "MM/dd", height: 136)
            }
        } else {
            HStack(alignment: .top, spacing: 20) {
                chartView(barWidth: 20, xFormat: "MM/dd", height: Self.height)
                // The figures beside the chart describe the day under the pointer, or the whole week.
                VStack(alignment: .leading, spacing: 9) {
                    total(pointed.map { text.date($0, "MM/dd") } ?? text("Total"), services.reduce(0) { $0 + value($1) }, ink: nil)
                    Divider()
                    ForEach(Array(services.enumerated()), id: \.element.id) { index, service in total(service.title, value(service), ink: ink(index)) }
                }.frame(width: 140)
            }
        }
    }
    private func chartView(barWidth: CGFloat, xFormat: String, height: CGFloat) -> some View {
        Chart(segments) { segment in
            BarMark(x: .value("Day", segment.day, unit: .day), yStart: .value("From", segment.from), yEnd: .value("To", segment.to), width: .fixed(barWidth))
                .foregroundStyle(ink(segment.service)).cornerRadius(3)
                .opacity(pointed == nil || pointed == segment.day ? 1 : 0.45)
                .accessibilityLabel(text.date(segment.day, "MM/dd") + " " + services[segment.service].title)
                .accessibilityValue(text.tokens(services[segment.service].days.first { $0.date == segment.day }?.tokens ?? 0))
        }
        .chartLegend(.hidden)
        .chartXAxis { AxisMarks(values: .stride(by: .day)) { value in AxisValueLabel(centered: true) { if let day = value.as(Date.self) { Text(text.date(day, xFormat)) } } } }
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
        .frame(height: height)
    }
    private func value(_ service: ServiceTokens) -> Int64 {
        guard let pointed else { return service.total }
        return service.days.first { $0.date == pointed }?.tokens ?? 0
    }
    private func total(_ name: String, _ tokens: Int64, ink: Color?) -> some View {
        HStack(spacing: 6) {
            if let ink { RoundedRectangle(cornerRadius: 2).fill(ink).frame(width: 9, height: 9).accessibilityHidden(true) }
            Text(name).font(.system(size: 11.5)).foregroundStyle(ink == nil ? .secondary : .primary).lineLimit(1); Spacer(minLength: 4)
            Text(text.tokens(tokens)).font(.system(size: ink == nil ? 19 : 13.5, design: .serif)).monospacedDigit().fixedSize()
        }.accessibilityElement(children: .combine)
    }
}
