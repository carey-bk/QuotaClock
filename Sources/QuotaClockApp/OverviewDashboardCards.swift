import SwiftUI
import QuotaCore

/// Shared card surface for the Overview Bento dashboard: crisp hairline stroke, subtle lift in light mode,
/// and elevated translucent surface in dark mode.
struct DashboardCard<Content: View>: View {
    var padding: CGFloat = 14
    var accentBorder = false
    var hovered = false
    @ViewBuilder let content: () -> Content
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    var body: some View {
        let fill: Color = scheme == .dark ? Color.white.opacity(hovered ? 0.065 : 0.045) : Color(nsColor: .controlBackgroundColor)
        let border: Color = accentBorder
            ? QuotaClockColors.accentBorder
            : Color.primary.opacity(contrast == .increased ? 0.35 : hovered ? 0.18 : (scheme == .dark ? 0.10 : 0.08))
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(border, lineWidth: accentBorder ? 1.2 : 1))
            .shadow(color: scheme == .dark ? .clear : Color.black.opacity(hovered ? 0.055 : 0.03), radius: hovered ? 5 : 3, y: 1)
    }
}

/// Top 4-card KPI strip: Quota Health, Next Reset, Active Codex (or Featured), and 7-Day Tokens / Balances.
struct DashboardKPIStrip: View {
    let dashboard: OverviewDashboard
    let now: Date
    let width: CGFloat
    let text: WindowText
    @Binding var filter: OverviewDashboard.Filter
    let openSource: (String) -> Void
    let scrollToTokens: () -> Void
    @Environment(\.colorScheme) private var scheme

    private var columns: [GridItem] {
        let count = width >= 680 ? 4 : 2
        return Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: count)
    }

    var body: some View {
        let summary = dashboard.summary
        LazyVGrid(columns: columns, spacing: 12) {
            healthCard(summary)
            nextResetCard(summary)
            codexOrFeaturedCard(summary)
            tokensOrBalanceCard(summary)
        }
    }

    private func healthCard(_ summary: OverviewDashboard.Summary) -> some View {
        let selected = filter == .attention
        return Button {
            guard summary.attentionCount > 0 else { return }
            withAnimation(.easeInOut(duration: 0.16)) {
                filter = selected ? .all : .attention
            }
        } label: {
            DashboardCard(padding: 14, accentBorder: selected) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        Text(text("Quota health")).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                        Spacer()
                        if summary.criticalCount > 0 {
                            Circle().fill(QuotaTone.critical.color(scheme) ?? .red).frame(width: 7, height: 7)
                        } else if summary.cautionCount > 0 {
                            Circle().fill(QuotaTone.caution.color(scheme) ?? .orange).frame(width: 7, height: 7)
                        } else {
                            Circle().fill(summary.earlyCount > 0 ? Color.secondary : QuotaClockColors.accent).frame(width: 7, height: 7)
                        }
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(summary.healthyCount)")
                            .font(.system(size: 26, weight: .regular, design: .serif)).monospacedDigit()
                            .foregroundStyle(.primary)
                        Text("/ \(summary.totalActive)")
                            .font(.system(size: 14, design: .serif)).monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        if summary.criticalCount + summary.cautionCount > 0 {
                            HStack(spacing: 8) {
                                if summary.criticalCount > 0 { Text(text("%d critical", summary.criticalCount)).foregroundStyle(QuotaTone.critical.color(scheme) ?? .red) }
                                if summary.cautionCount > 0 { Text(text("%d low", summary.cautionCount)).foregroundStyle(QuotaTone.caution.color(scheme) ?? .orange) }
                            }
                        }
                        if summary.attentionCount == 0 { Text(text("All clear")).foregroundStyle(.secondary) }
                        // Not low yet, so not coloured either.
                        if summary.earlyCount > 0 { Text(text("%d may run out early", summary.earlyCount)).foregroundStyle(.secondary) }
                    }
                    .font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.85)
                }
                .frame(minHeight: 72, maxHeight: .infinity, alignment: .topLeading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func nextResetCard(_ summary: OverviewDashboard.Summary) -> some View {
        let reset = summary.nextReset
        return Button {
            if let id = reset?.source.id { openSource(id) }
        } label: {
            DashboardCard(padding: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(text("Next reset")).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                    if let reset {
                        Text(QuotaFormat.countdown(to: reset.date, now: now))
                            .font(.system(size: 26, weight: .regular, design: .serif)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.7)
                        HStack(spacing: 5) {
                            ServiceMark(familyID: reset.source.familyID).frame(width: 12, height: 12)
                            let label = [reset.source.title, reset.source.nickname].compactMap { $0 }.joined(separator: " ")
                            let suffix = reset.kind == .short ? text("5H") : reset.kind == .long ? text("WEEKLY") : text("Reset credits")
                            Text("\(label) · \(suffix)")
                                .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                        }
                    } else {
                        Text("—").font(.system(size: 26, design: .serif)).foregroundStyle(.secondary)
                        Text(text("No reset scheduled")).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .frame(minHeight: 72, maxHeight: .infinity, alignment: .topLeading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(reset == nil)
        .accessibilityElement(children: .combine)
    }

    private func codexOrFeaturedCard(_ summary: OverviewDashboard.Summary) -> some View {
        let target = summary.activeCodex ?? dashboard.allSources.first
        return Button {
            if let id = target?.id { openSource(id) }
        } label: {
            DashboardCard(padding: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    let columns = target?.rowColumns
                    HStack(spacing: Self.columnSpacing) {
                        Text(text(summary.activeCodex != nil ? "Active Codex" : "Featured"))
                            .font(.system(size: 11, weight: .medium)).frame(maxWidth: .infinity, alignment: .leading)
                        if columns != nil {
                            ForEach(["5H", "WEEKLY"], id: \.self) { key in
                                Text(text(key)).font(.system(size: 10, weight: .medium)).frame(width: Self.columnWidth, alignment: .trailing).accessibilityHidden(true)
                            }
                        } else if let name = target?.nickname { Text(name).font(.system(size: 11, design: .serif)).italic() }
                    }.foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                    if let target, let columns {
                        accountFigures(Text(target.nickname ?? target.title).font(.system(size: 14, design: .serif)).italic(), target, columns, size: 18)
                            .frame(height: 31)
                        if let spare = summary.recommendedCodex, let columns = spare.rowColumns {
                            accountFigures(Text(spareLabel(spare.nickname ?? spare.title)), spare, columns, size: 12)
                        }
                    } else if let target {
                        Text(target.headline ?? "—")
                            .font(.system(size: 26, weight: .regular, design: .serif)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text(target.accountLabel ?? text(target.headlineLabel))
                            .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    } else {
                        Text("—").font(.system(size: 26, design: .serif)).foregroundStyle(.secondary)
                        Text(" ").font(.system(size: 11))
                    }
                }
                .frame(minHeight: 72, maxHeight: .infinity, alignment: .topLeading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(target == nil)
        .accessibilityElement(children: .combine)
    }

    private static let columnWidth: CGFloat = 38, columnSpacing: CGFloat = 4
    /// An account with both figures under the card's fixed headings, so no number stands without its period.
    private func accountFigures(_ name: Text, _ source: SourcePresentation, _ columns: (fiveHour: QuotaWindowPresentation?, weekly: QuotaWindowPresentation?), size: CGFloat) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.columnSpacing) {
            name.lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, alignment: .leading)
            ForEach([columns.fiveHour, columns.weekly].indices, id: \.self) { index in
                let window = [columns.fiveHour, columns.weekly][index]
                Text(window.map { QuotaFormat.percentage($0.remaining) } ?? "—")
                    .font(.system(size: size, design: .serif)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    .foregroundStyle(window?.tone.color(scheme) ?? (size > 14 ? .primary : .secondary))
                    .frame(width: Self.columnWidth, alignment: .trailing)
                    .accessibilityLabel(window.map { text.window($0, of: source) + " " + QuotaFormat.percentage($0.remaining) } ?? "")
            }
        }.opacity(source.isStale ? 0.65 : 1)
    }
    private func spareLabel(_ name: String) -> AttributedString {
        var line = AttributedString(text("Best: %@", name)); line.font = .system(size: 11); line.foregroundColor = .secondary
        if let range = line.range(of: name, options: .backwards) { line[range].font = .system(size: 12, design: .serif).italic(); line[range].foregroundColor = .primary }
        return line
    }

    private func tokensOrBalanceCard(_ summary: OverviewDashboard.Summary) -> some View {
        let hasTokens = summary.totalTokens7d > 0
        let firstBalance = summary.balances.first
        let card = DashboardCard(padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(text(hasTokens ? "7-day tokens" : "Balances"))
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                if hasTokens {
                    Text(text.tokens(summary.totalTokens7d))
                        .font(.system(size: 26, weight: .regular, design: .serif)).monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    let names = dashboard.tokens.prefix(3).map(\.title).joined(separator: " · ")
                    Text(names.isEmpty ? "—" : names)
                        .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                } else if let firstBalance {
                    Text(firstBalance.headline)
                        .font(.system(size: 26, weight: .regular, design: .serif)).monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text(firstBalance.title)
                        .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                } else {
                    Text("—").font(.system(size: 26, design: .serif)).foregroundStyle(.secondary)
                    Text(text("%d healthy", summary.healthyCount))
                        .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .frame(minHeight: 72, maxHeight: .infinity, alignment: .topLeading)
        }
        return Group {
            if hasTokens || firstBalance != nil {
                Button {
                    if hasTokens { scrollToTokens() }
                    else if let id = firstBalance?.id { openSource(id) }
                } label: {
                    card.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                card
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Compact alert banner: shows urgent items (sign-in broken / exhausted) immediately;
/// collapses secondary warnings so alerts never push the core dashboard off-screen.
struct DashboardAlertBanner: View {
    let dashboard: OverviewDashboard
    let now: Date
    let text: WindowText
    let openSource: (String) -> Void
    @State private var expanded = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let all = dashboard.notices
        let primaryCount = dashboard.urgentNotices.isEmpty ? min(1, all.count) : min(2, dashboard.urgentNotices.count)
        let shown = expanded ? all : Array(all.prefix(primaryCount))
        let hiddenCount = max(0, all.count - primaryCount)

        DashboardCard(padding: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(text("Needs attention")).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                    if hiddenCount > 0 {
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) { expanded.toggle() }
                        } label: {
                            HStack(spacing: 4) {
                                Text(expanded ? text("Show less") : text("%d more alerts", hiddenCount))
                                Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.system(size: 9, weight: .semibold))
                            }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Color.primary.opacity(0.05), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, notice in
                    if index > 0 { Divider().opacity(0.45) }
                    Button { openSource(notice.id) } label: {
                        noticeRow(notice).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private func noticeRow(_ notice: SourceNotice) -> some View {
        let source = notice.source
        var reset: Date?
        if case .low(let windows) = notice.kind { reset = windows.first?.resetAt }
        else if case .runsOutEarly(let window, _) = notice.kind { reset = window.resetAt }
        let early = if case .runsOutEarly = notice.kind { true } else { false }
        // Colour is for low quotas and broken logins. A quota that only runs out early is not low yet.
        let dotColor: Color = notice.isUrgent
            ? (QuotaTone.critical.color(scheme) ?? .red)
            : early ? Color.secondary.opacity(0.5) : (QuotaTone.caution.color(scheme) ?? .orange)

        return HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2).fill(dotColor).frame(width: 3, height: 18)
            ServiceMark(familyID: source.familyID).frame(width: 15)
            SourceTitle(source: source, size: 13).frame(width: 126, alignment: .leading)
            switch notice.kind {
            case .signIn:
                Text(text("Sign in again to keep reading this quota.")).lineLimit(1)
            case .low(let windows):
                HStack(spacing: 12) {
                    ForEach(windows.prefix(2)) { windowAmount($0, of: source) }
                }
            case .runsOutEarly(let window, let date):
                Text(text("%1$@ · at this pace runs out around %2$@, %3$@ before it resets",
                          text.window(window, of: source), text.clock(date),
                          window.resetAt.map { QuotaFormat.countdown(to: $0, now: date) } ?? ""))
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            Spacer(minLength: 8)
            if let reset {
                Text(text("Resets in %@", QuotaFormat.countdown(to: reset, now: now)))
                    .foregroundStyle(.secondary).monospacedDigit().fixedSize()
            }
            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
        }
        .font(.system(size: 12))
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private func windowAmount(_ window: QuotaWindowPresentation, of source: SourcePresentation) -> some View {
        let name = text.window(window, of: source), gone = window.remaining < 0.5
        let value = gone ? text("used up") : QuotaFormat.percentage(window.remaining)
        var line = AttributedString(gone ? name + " · " + value : text("%1$@ · %2$@ remaining", name, value))
        if let range = line.range(of: value, options: .backwards) {
            line[range].foregroundColor = window.tone.color(scheme) ?? .primary
            line[range].font = .system(size: 12, weight: .medium)
        }
        return Text(line).lineLimit(1)
    }
}

/// Bento card for one subscription or model-pool source, displaying its real window labels and optional sparkline.
struct SubscriptionQuotaCard: View {
    let source: SourcePresentation
    let provider: ProviderQuota
    let enabled: Bool
    let now: Date
    let text: WindowText
    let openSource: () -> Void
    @State private var hovered = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let windows = source.cardWindows
        Button(action: openSource) {
            DashboardCard(padding: 15, hovered: hovered) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 8) {
                        ServiceMark(familyID: source.familyID).frame(width: 18, height: 18)
                        SourceTitle(source: source, label: source.accountLabel ?? source.rowFamily, size: 15)
                        Spacer(minLength: 6)
                        if !enabled {
                            statusPill(text("Paused"), color: .secondary)
                        } else if case .signInRequired = source.status {
                            statusPill(text("Sign In Required"), color: QuotaTone.critical.color(scheme) ?? .red)
                        } else if let credits = provider.bankResetCount, credits > 0 {
                            Label("\(credits)", systemImage: "ticket")
                                .font(.system(size: 10, weight: .medium)).monospacedDigit()
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                        }
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.tertiary).opacity(hovered ? 1 : 0.55)
                    }

                    if let statusNote = cardNote {
                        Text(statusNote).font(.system(size: 12)).foregroundStyle(.secondary).padding(.vertical, 8)
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(windows) { window in
                                windowRow(window)
                            }
                        }
                        .opacity(source.isStale ? 0.65 : 1)
                    }

                    Spacer(minLength: 0)

                    if let trend = provider.trend, trend.values.count >= 2 {
                        HStack(alignment: .bottom, spacing: 10) {
                            // Coloured by the window it draws. Another one being low must not paint this line.
                            QuotaSparkline(values: trend.values, tint: trend.values.last.flatMap { QuotaTone(remaining: $0).color(scheme) })
                                .frame(height: 22)
                            if let updated = source.updatedAt {
                                Text(text.ago(updated, now: now))
                                    .font(.system(size: 10)).foregroundStyle(.tertiary).fixedSize()
                            }
                        }
                        .padding(.top, 2)
                    }
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityElement(children: .combine)
    }

    private var cardNote: String? {
        if !enabled { return text("Paused") }
        if case .signInRequired = source.status { return text("Sign in again to keep reading this quota.") }
        if case .empty(let reason) = source.status { return text(reason) }
        return nil
    }

    private func windowRow(_ window: QuotaWindowPresentation) -> some View {
        let tint = window.tone.color(scheme)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(text.window(window, of: source))
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 4)
                if let reset = window.resetAt {
                    Text(window.notStarted ? text("Not started") : QuotaFormat.countdown(to: reset, now: now))
                        .font(.system(size: 10.5)).monospacedDigit().foregroundStyle(.secondary)
                }
                Text(QuotaFormat.percentage(window.remaining))
                    .font(.system(size: 17, weight: .regular, design: .serif)).monospacedDigit()
                    .foregroundStyle(tint ?? .primary).frame(minWidth: 42, alignment: .trailing)
            }
            QuotaBar(remaining: window.remaining, tint: tint, height: 5)
            if window.remaining > 0.5, case .runsOut(let date) = window.pace, let reset = window.resetAt,
               let duration = window.duration, reset.timeIntervalSince(date) > duration * SourceNotice.earlyShare {
                Text(text("Runs out around %@", text.clock(date)))
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }
        }
    }

    private func statusPill(_ title: String, color: Color) -> some View {
        Text(title).font(.system(size: 10, weight: .medium)).foregroundStyle(color)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(color.opacity(0.12), in: Capsule())
    }
}

/// Dedicated multi-account Codex comparison card with recommended spare badge and inline-confirmed quick switch.
struct CodexPoolCard: View {
    @ObservedObject var model: SnapshotController
    let sources: [SourcePresentation]
    let recommended: SourcePresentation?
    let now: Date
    let text: WindowText
    let openSource: (String) -> Void
    /// The account to switch to, kept while the dialog closes so that its title does not change.
    @State private var requested: ProviderAccount?
    @State private var confirming = false
    @State private var hoveredID: String?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let busy = model.signingIn || model.switchingAccountID != nil
        DashboardCard(padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    ServiceMark(familyID: "codex").frame(width: 17, height: 17)
                    Text("Codex").font(.system(size: 15, weight: .regular, design: .serif))
                    Text("\(sources.count)")
                        .font(.system(size: 10, weight: .medium)).monospacedDigit()
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6).padding(.vertical, 1.5)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                    Spacer()
                    if let stage = model.accountSwitchStage {
                        HStack(spacing: 6) {
                            ProgressView().controlSize(.mini)
                            Text(text(stage)).font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                    } else if let feedback = model.accountSwitchFeedback {
                        Text(text(feedback)).font(.system(size: 11)).foregroundStyle(.secondary)
                    } else if let rec = recommended {
                        let recName = rec.nickname ?? rec.title
                        Text(text("Best available: %@", recName))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(QuotaClockColors.accent)
                            .padding(.horizontal, 8).padding(.vertical, 2.5)
                            .background(QuotaClockColors.accentSoft, in: Capsule())
                    }
                }

                // Compact column header aligned with the two Codex windows.
                HStack(spacing: 12) {
                    Color.clear.frame(width: 164, height: 1)
                    Text(text("5H")).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    Text(text("WEEKLY")).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    Color.clear.frame(width: 124, height: 1)
                }
                .padding(.horizontal, 8)
                .accessibilityHidden(true)

                VStack(spacing: 4) {
                    ForEach(sources) { source in
                        accountRow(source, busy: busy)
                    }
                }
            }
        }
        .confirmationDialog(text("Switch to %@?", requested?.signature ?? ""), isPresented: $confirming) {
            if let requested {
                Button(text("Switch")) {
                    // The account may have lost its login since the button was drawn; its page then goes on with signing in.
                    if !requested.switchOption(currentIdentity: model.currentCodexIdentity).canSwitch { openSource(requested.sourceID) }
                    model.switchCodexAccount(requested)
                }
            }
            Button(text("Cancel"), role: .cancel) { }
        } message: { Text(text("This restarts Codex and interrupts running tasks.")) }
    }

    private func accountRow(_ source: SourcePresentation, busy: Bool) -> some View {
        let provider = model.quota(source.id)
        let isCurrent = source.isCurrentLogin == true
        let account = model.accounts.first { $0.sourceID == source.id }
        let isSwitching = account != nil && model.switchingAccountID == account?.id
        let fiveHour = source.windows.first { $0.span == .fiveHour }
        let weekly = source.windows.first { $0.span == .weekly }
        let credits = provider.bankResetCount ?? 0

        return HStack(spacing: 12) {
            Button { openSource(source.id) } label: {
                HStack(spacing: 8) {
                    Image(systemName: isCurrent ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isCurrent ? QuotaClockColors.accent : .secondary.opacity(0.35))
                        .frame(width: 16)
                    SourceTitle(source: source, label: source.accountLabel, size: 13.5, grouped: true)
                    Spacer(minLength: 0)
                }
                .frame(width: 164, alignment: .leading)
                .contentShape(Rectangle())
            }.buttonStyle(.plain)

            Group {
                if !model.enabled(source.id) {
                    Text(text("Paused")).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                } else if case .signInRequired = source.status {
                    Text(text("Sign In Required")).font(.system(size: 11)).foregroundStyle(QuotaTone.critical.color(scheme) ?? .red).frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    windowCell(fiveHour)
                    windowCell(weekly)
                }
            }
            .opacity(source.isStale ? 0.65 : 1)

            HStack(spacing: 6) {
                if credits > 0 {
                    HStack(spacing: 2) {
                        Image(systemName: "ticket").font(.system(size: 9.5))
                        Text("\(credits)").font(.system(size: 10, weight: .medium)).monospacedDigit()
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(Color.primary.opacity(0.06), in: Capsule())
                    .help(provider.bankResetExpiresAt.map { text("Reset credit expires") + " · " + text.clock($0) } ?? text("Reset credits"))
                }
                Spacer(minLength: 0)
                if isCurrent {
                    Text(text("Current"))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(QuotaClockColors.accent)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(QuotaClockColors.accentSoft, in: Capsule())
                } else if isSwitching {
                    ProgressView().controlSize(.mini)
                } else if let account {
                    Button(text("Switch")) {
                        if account.switchOption(currentIdentity: model.currentCodexIdentity).canSwitch {
                            requested = account; confirming = true
                        } else {
                            openSource(source.id)
                            model.switchCodexAccount(account)
                        }
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 9).padding(.vertical, 3.5)
                    .background(Color.primary.opacity(hoveredID == source.id ? 0.10 : 0.055), in: RoundedRectangle(cornerRadius: 6))
                    .buttonStyle(.plain)
                    .disabled(busy)
                }
            }
            .frame(width: 124, alignment: .trailing)
        }
        .padding(.horizontal, 8).padding(.vertical, 7)
        .background(
            isCurrent
                ? QuotaClockColors.accentSoft
                : Color.primary.opacity(hoveredID == source.id ? 0.04 : 0),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .onHover { hoveredID = $0 ? source.id : (hoveredID == source.id ? nil : hoveredID) }
    }

    @ViewBuilder private func windowCell(_ window: QuotaWindowPresentation?) -> some View {
        if let window {
            let tint = window.tone.color(scheme)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(QuotaFormat.percentage(window.remaining))
                        .font(.system(size: 15, design: .serif)).monospacedDigit()
                        .foregroundStyle(tint ?? .primary)
                    Spacer(minLength: 2)
                    if let reset = window.resetAt {
                        Text(window.notStarted ? text("Not started") : QuotaFormat.countdown(to: reset, now: now))
                            .font(.system(size: 10)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                QuotaBar(remaining: window.remaining, tint: tint, height: 4)
            }
            .frame(maxWidth: .infinity)
        } else {
            Text("—").font(.system(size: 14, design: .serif)).foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Compact card for balance or pay-as-you-go services (DeepSeek, Kimi API, Custom API).
struct BalanceSourceCard: View {
    let source: SourcePresentation
    let provider: ProviderQuota
    let enabled: Bool
    let now: Date
    let text: WindowText
    let openSource: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: openSource) {
            DashboardCard(padding: 14, hovered: hovered) {
                HStack(spacing: 12) {
                    ServiceMark(familyID: source.familyID).frame(width: 18, height: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        SourceTitle(source: source, size: 14)
                        Text(enabled ? text(source.headlineLabel) : text("Paused"))
                            .font(.system(size: 10.5)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    if let trend = provider.trend, trend.values.count >= 2,
                       let lo = trend.values.min(), let hi = trend.values.max(), hi - lo > 0.005 {
                        QuotaSparkline(values: trend.values, tint: nil)
                            .frame(width: 56, height: 20)
                    }
                    Text(enabled ? (source.headline ?? "—") : "—")
                        .font(.system(size: 20, design: .serif)).monospacedDigit()
                        .opacity(source.isStale ? 0.65 : 1)
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityElement(children: .combine)
    }
}

/// Chronological 7-day upcoming reset schedule replacing the sparse half-width horizontal dot axis.
struct UpcomingResetsCard: View {
    let resets: [OverviewDashboard.UpcomingReset]
    let now: Date
    let text: WindowText
    let openSource: (String) -> Void
    @State private var hoveredID: String?

    var body: some View {
        DashboardCard(padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(text("Upcoming resets")).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                }
                if resets.isEmpty {
                    Text(text("No upcoming resets in 7 days.")).font(.system(size: 12)).foregroundStyle(.secondary).padding(.vertical, 12)
                } else {
                    let shown = OverviewDashboard.listed(resets, limit: 6)
                    let hasMultiDay = shown.contains { !Calendar.current.isDate($0.date, inSameDayAs: now) }
                    VStack(spacing: 4) {
                        ForEach(shown) { item in
                            Button { openSource(item.source.id) } label: {
                                HStack(spacing: 6) {
                                    marker(item.kind)
                                    Text(text.clock(item.date))
                                        .font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary)
                                        .frame(width: hasMultiDay ? 68 : 40, alignment: .leading)
                                    ServiceMark(familyID: item.source.familyID).frame(width: 13, height: 13)
                                    let name = [item.source.title, item.source.nickname].compactMap { $0 }.joined(separator: " ")
                                    Text(name).font(.system(size: 12, design: .serif)).lineLimit(1).layoutPriority(1)
                                    Text(kindLabel(item))
                                        .font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                                    Spacer(minLength: 4)
                                    Text(QuotaFormat.countdown(to: item.date, now: now))
                                        .font(.system(size: 11, weight: .medium)).monospacedDigit().foregroundStyle(.primary).fixedSize()
                                }
                                .padding(.horizontal, 6).padding(.vertical, 5)
                                .background(Color.primary.opacity(hoveredID == item.id ? 0.05 : 0), in: RoundedRectangle(cornerRadius: 6))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .onHover { hoveredID = $0 ? item.id : (hoveredID == item.id ? nil : hoveredID) }
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func kindLabel(_ item: OverviewDashboard.UpcomingReset) -> String {
        switch item.kind {
        case .short: text("5H")
        case .long: text("WEEKLY")
        case .credit:
            if let count = item.creditCount { "\(text("Reset credits")) ×\(count)" }
            else { text("Reset credit expires") }
        }
    }

    @ViewBuilder private func marker(_ kind: ResetMarker.Kind) -> some View {
        switch kind {
        case .long:
            Circle().fill(Color.primary.opacity(0.8)).frame(width: 7, height: 7).frame(width: 12)
        case .short:
            Circle().strokeBorder(Color.primary.opacity(0.65), lineWidth: 1.5).frame(width: 7, height: 7).frame(width: 12)
        case .credit:
            Image(systemName: "ticket").font(.system(size: 9.5)).foregroundStyle(QuotaClockColors.accent).frame(width: 12)
        }
    }
}

/// Minimalist vector sparkline for recorded quota/balance trends inside Bento cards.
struct QuotaSparkline: View {
    let values: [Double]
    let tint: Color?

    var body: some View {
        GeometryReader { area in
            let w = area.size.width, h = area.size.height
            if values.count >= 2, w > 4, h > 4 {
                let rawMin = values.min() ?? 0
                let rawMax = values.max() ?? 0
                let rawSpan = rawMax - rawMin
                let points: [CGPoint] = values.enumerated().map { idx, value in
                    let x = w * CGFloat(idx) / CGFloat(values.count - 1)
                    let y: CGFloat
                    if rawSpan < 0.001 {
                        y = h * 0.5
                    } else {
                        let pad = rawSpan * 0.18
                        let lo = rawMin - pad
                        let span = rawSpan + pad * 2
                        y = h - ((CGFloat(value - lo) / CGFloat(span)) * (h - 4) + 2)
                    }
                    return CGPoint(x: x, y: y)
                }
                let strokeColor = (tint ?? Color.primary).opacity(0.55)
                ZStack {
                    if rawSpan >= 0.001 {
                        Path { path in
                            guard let first = points.first, let last = points.last else { return }
                            path.move(to: CGPoint(x: first.x, y: h))
                            for p in points { path.addLine(to: p) }
                            path.addLine(to: CGPoint(x: last.x, y: h))
                            path.closeSubpath()
                        }
                        .fill(LinearGradient(colors: [strokeColor.opacity(0.18), strokeColor.opacity(0.0)], startPoint: .top, endPoint: .bottom))
                    }

                    Path { path in
                        guard let first = points.first else { return }
                        path.move(to: first)
                        for p in points.dropFirst() { path.addLine(to: p) }
                    }
                    .stroke(strokeColor, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
