import SwiftUI
import QuotaCore

// Layouts for percentage subscriptions and for model-family grids.
extension ProviderCard {
    // Only percentage subscription windows use this layout; API balances retain their own semantics.
    var usesSubscriptionLayout: Bool {
        guard let provider, !provider.limits.isEmpty else { return false }
        return ["kimi", "glm", "bailian", "antigravity"].contains(provider.baseProviderID)
            && (provider.products == nil || provider.primaryMeter?.kind == .percentageQuota)
    }
    func subscriptionName(_ limit: LimitWindow) -> String {
        if provider?.baseProviderID == "claude-code" {
            if limit.id == "five_hour" { return AppText.value("5-hour", language) }
            if limit.id == "seven_day" { return AppText.value(composition == .full ? "All models" : "Weekly", language) }
            if limit.displayName.hasSuffix(" Weekly") {
                return String(limit.displayName.dropLast(7)) + " · " + AppText.value("Weekly", language)
            }
        }
        return AppText.value(limit.displayName, language)
    }
    func subscriptionReset(_ limit: LimitWindow) -> String {
        guard let date = limit.resetAt else { return AppText.value("Reset time unavailable", language) }
        let f = DateFormatter()
        f.locale = Locale(identifier: language.localeIdentifier)
        f.dateFormat = "MM/dd HH:mm"
        return AppText.value("RESET", language) + " " + f.string(from: date)
    }
    func subscriptionRow(_ limit: LimitWindow, detailed: Bool) -> some View {
        VStack(alignment: .leading, spacing: s(detailed ? 4 : 3)) {
            HStack(alignment: .firstTextBaseline, spacing: s(4)) {
                Text(subscriptionName(limit)).lineLimit(1).minimumScaleFactor(0.65)
                Spacer(minLength: s(2))
                Text(QuotaFormat.percentage(limit.remainingPercentage)).monospacedDigit().fixedSize()
            }.font(sans(detailed ? 11 : 9, weight: .semibold))
            progressBar(limit.remainingPercentage, height: detailed ? 6 : 4)
            if detailed {
                Text(subscriptionReset(limit)).font(sans(8)).foregroundStyle(muted).lineLimit(1)
            }
        }.accessibilityLabel(subscriptionName(limit) + ", " + QuotaFormat.percentage(limit.remainingPercentage)
                                  + " " + AppText.value("Remaining", language) + ", " + subscriptionReset(limit))
    }
    var subscriptionContent: some View {
        let full = composition == .full
        let compact = composition == .compact
        let others = provider?.limits.filter { $0.id != primary?.id } ?? []
        let visible = Array(others.prefix(compact ? 1 : 3))
        return VStack(alignment: .leading, spacing: s(full ? 7 : 5)) {
            header(compact: compact)
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: s(18)) {
                VStack(alignment: .leading, spacing: s(-2)) {
                    Text(metric ?? "—")
                        .font(.system(size: s(full ? 70 : compact ? 43 : 48), design: .serif))
                        .foregroundStyle(tint(primary?.remainingPercentage, else: ink))
                        .opacity(valueOpacity)
                        .lineLimit(1).minimumScaleFactor(0.55)
                    Text(AppText.value("Remaining", language))
                        .font(editorial(full ? 24 : 14, text: AppText.value("Remaining", language)))
                        .foregroundStyle(muted).lineLimit(1)
                    if full, let primary {
                        Text(subscriptionName(primary)).font(sans(10, weight: .semibold))
                            .foregroundStyle(muted).padding(.top, s(6))
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if !full && !compact && !visible.isEmpty {
                    Rectangle().fill(rule).frame(width: s(1), height: s(70))
                    VStack(spacing: s(9)) {
                        ForEach(visible) { subscriptionRow($0, detailed: false) }
                    }.frame(maxWidth: .infinity)
                }
            }
            Spacer(minLength: 0)
            if full {
                if !visible.isEmpty {
                    HStack {
                        Text(AppText.value(provider?.baseProviderID == "claude-code" ? "Weekly Remaining" : "Remaining", language))
                        Spacer()
                        if let plan = provider?.planName { Text(plan) }
                    }.font(sans(10, weight: .semibold)).foregroundStyle(muted)
                    ForEach(visible) { subscriptionRow($0, detailed: true) }
                } else if let primary { subscriptionRow(primary, detailed: true) }
            } else if compact, let limit = visible.first {
                subscriptionRow(limit, detailed: false)
            } else if let footerLimit = secondary ?? primary {
                Text(subscriptionName(footerLimit) + " · " + subscriptionReset(footerLimit))
                    .font(sans(8)).foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.7)
            }
            if others.count > visible.count {
                Text(String(format: AppText.value("+%d more limits", language), others.count - visible.count))
                    .font(sans(8)).foregroundStyle(muted).lineLimit(1)
                    .help(others.dropFirst(visible.count).map { subscriptionName($0) + " " + QuotaFormat.percentage($0.remainingPercentage) + " · " + subscriptionReset($0) }.joined(separator: "\n"))
            }
        }.padding(s(full ? 20 : compact ? 12 : 14))
    }

    // MARK: Model-family grid (Antigravity: Gemini and Claude/GPT, each with 5h and weekly pools)

    var modelMatrix: QuotaMatrix<LimitWindow>? {
        guard provider?.baseProviderID == "antigravity", let limits = provider?.limits, provider?.products == nil || provider?.primaryMeter?.kind == .percentageQuota
        else { return nil }
        return QuotaMatrix(limits) { $0.displayName }
    }
    func windowLabel(_ window: QuotaMatrix<LimitWindow>.Window) -> String {
        AppText.value(window == .fiveHour ? "5H" : "WEEKLY", language)
    }
    func matrixHeroLabel(_ matrix: QuotaMatrix<LimitWindow>) -> String {
        guard let primary else { return AppText.value("Remaining", language) }
        for family in matrix.families {
            for window in matrix.windows where matrix.item(family, window)?.id == primary.id {
                return family + " · " + AppText.value(window == .fiveHour ? "5-hour" : "Weekly", language)
            }
        }
        return subscriptionName(primary)
    }
    func shortReset(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.localeIdentifier)
        formatter.timeZone = .current
        formatter.dateFormat = date.timeIntervalSinceNow < 86_400 ? "HH:mm" : "MM/dd"
        return formatter.string(from: date)
    }
    /// One pool: value, bar and, when there is room, when it refills.
    func matrixCell(_ limit: LimitWindow?, size: CGFloat, bar: CGFloat, showsReset: Bool) -> some View {
        VStack(alignment: .leading, spacing: s(3)) {
            HStack(alignment: .firstTextBaseline, spacing: s(4)) {
                Text(limit.map { QuotaFormat.percentage($0.remainingPercentage) } ?? "—")
                    .font(editorial(size, text: "0")).monospacedDigit()
                    .foregroundStyle(tint(limit?.remainingPercentage, else: ink))
                    .lineLimit(1).fixedSize()
                Spacer(minLength: 0)
                if showsReset, let limit, limit.remainingPercentage < 100 || limit.resetAt != nil {
                    Text(shortReset(limit.resetAt)).font(sans(size * 0.5, weight: .medium))
                        .foregroundStyle(muted).monospacedDigit().lineLimit(1)
                }
            }.opacity(valueOpacity)
            progressBar(limit?.remainingPercentage ?? 0, height: bar)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    func matrixGrid(_ matrix: QuotaMatrix<LimitWindow>, labelWidth: CGFloat, labelSize: CGFloat,
                            valueSize: CGFloat, bar: CGFloat, rowSpacing: CGFloat, showsReset: Bool,
                            columnSpacing: CGFloat = 12) -> some View {
        VStack(alignment: .leading, spacing: s(rowSpacing)) {
            HStack(spacing: s(columnSpacing)) {
                Color.clear.frame(width: s(labelWidth), height: 1)
                ForEach(matrix.windows, id: \.self) { window in
                    Text(windowLabel(window)).frame(maxWidth: .infinity, alignment: .leading)
                }
            }.font(sans(labelSize * 0.85, weight: .semibold)).tracking(s(0.5)).foregroundStyle(muted).lineLimit(1)
            ForEach(matrix.families, id: \.self) { family in
                HStack(alignment: .bottom, spacing: s(columnSpacing)) {
                    Text(family).font(sans(labelSize, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6)
                        .frame(width: s(labelWidth), alignment: .leading)
                        .padding(.bottom, s(bar))
                    ForEach(matrix.windows, id: \.self) { window in
                        matrixCell(matrix.item(family, window), size: valueSize, bar: bar, showsReset: showsReset)
                    }
                }.accessibilityElement(children: .ignore)
                    .accessibilityLabel(family + ": " + matrix.windows.map { window in
                        windowLabel(window) + " " + (matrix.item(family, window).map { QuotaFormat.percentage($0.remainingPercentage) } ?? "—")
                    }.joined(separator: ", "))
            }
        }
    }
    /// The hero pool as a full-width bar, the way Claude shows its weekly limit.
    func matrixHeroBar(_ label: String) -> some View {
        VStack(alignment: .leading, spacing: s(composition == .full ? 6 : 5)) {
            HStack(alignment: .firstTextBaseline, spacing: s(3)) {
                Text(label.uppercased() + (primary?.resetAt == nil ? "" : "  ·  " + AppText.value("RESET", language) + " " + claudeDate(primary?.resetAt)))
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: s(3))
                Text(QuotaFormat.percentage(primary?.remainingPercentage ?? 0))
            }.font(sans(composition == .full ? 10 : 9.5, weight: .semibold)).tracking(s(0.5)).foregroundStyle(muted)
            progressBar(primary?.remainingPercentage ?? 0, height: composition == .full ? 8 : 7)
        }
    }
    func matrixContent(_ matrix: QuotaMatrix<LimitWindow>) -> some View {
        let full = composition == .full, compact = composition == .compact
        let heroLabel = matrixHeroLabel(matrix)
        return VStack(alignment: .leading, spacing: s(full ? 8 : compact ? 4 : 5)) {
            header(compact: compact)
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: s(full ? 14 : 10)) {
                VStack(alignment: .leading, spacing: s(-2)) {
                    Text(metric ?? "—")
                        .font(.system(size: s(full ? 64 : compact ? 40 : 62), design: .serif))
                        .foregroundStyle(tint(primary?.remainingPercentage, else: ink))
                        .opacity(valueOpacity).lineLimit(1).minimumScaleFactor(0.55)
                        .contentTransition(.numericText())
                    Text(heroLabel).font(editorial(full ? 19 : compact ? 12 : 14, text: heroLabel))
                        .foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.6)
                }.frame(width: compact ? nil : s(full ? 170 : 112), alignment: .leading)
                if full {
                    Rectangle().fill(rule).frame(width: s(1), height: s(76))
                    VStack(alignment: .leading, spacing: s(7)) {
                        if let plan = provider?.planName { metadata("PLAN", plan, labelSize: 10, valueSize: 22) }
                        if !statusCopy.isEmpty {
                            Text(statusCopy).font(editorial(13, text: statusCopy)).italic()
                                .foregroundStyle(muted).lineLimit(4).minimumScaleFactor(0.82)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                } else if !compact {
                    Rectangle().fill(rule).frame(width: s(1), height: s(72))
                    matrixGrid(matrix, labelWidth: 56, labelSize: 9, valueSize: 14, bar: 3, rowSpacing: 7, showsReset: false, columnSpacing: 9)
                        .frame(maxWidth: .infinity)
                }
            }
            Spacer(minLength: 0)
            if !compact, primary != nil { matrixHeroBar(heroLabel) }
            if full {
                Rectangle().fill(rule).frame(height: s(0.5)).padding(.vertical, s(2))
                matrixGrid(matrix, labelWidth: 72, labelSize: 11, valueSize: 19, bar: 5, rowSpacing: 8, showsReset: true)
            } else if compact {
                matrixGrid(matrix, labelWidth: 52, labelSize: 8, valueSize: 11, bar: 2.5, rowSpacing: 4, showsReset: false, columnSpacing: 6)
            }
        }.padding(s(full ? 20 : compact ? 12 : 14))
    }
}
