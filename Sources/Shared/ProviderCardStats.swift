import SwiftUI
import QuotaCore

// Token statistics and the seven-day chart.
extension ProviderCard {
    func claudeDate(_ date: Date?, short: Bool = false) -> String {
        guard let date else { return "—" }
        let f = DateFormatter(); f.locale = Locale(identifier: language.localeIdentifier)
        f.dateFormat = short ? "MM/dd HH:mm" : "MM/dd HH:mm"
        return f.string(from: date)
    }
    /// Resets that are still there to use. Without any, the card has no word about them at all.
    var unusedResets: UnusedResets? { provider?.unusedResets(at: Date()) }
    var nextResetExpiry: String? { unusedResets?.cards.first?.expiresAt.map { claudeDate($0) } }
    var extraUsageText: String {
        guard let extra = provider?.claudeExtraUsage else { return "—" }
        guard extra.enabled else { return AppText.value("Disabled", language) }
        guard let used = extra.used, let currency = extra.currency else { return "—" }
        let f = NumberFormatter(); f.numberStyle = .currency; f.currencyCode = currency
        f.locale = Locale(identifier: language.localeIdentifier); f.maximumFractionDigits = 2
        let amount = f.string(from: NSNumber(value: used)) ?? "—"
        if let limit = extra.limit { return amount + " / " + (f.string(from: NSNumber(value: limit)) ?? "—") }
        return amount
    }
    var hasClaudeLocalUsage: Bool {
        guard let usage = provider?.usage else { return false }
        return usage.totalTokens != nil || usage.lastDailyTokens != nil || usage.peakDailyTokens != nil
            || !(usage.dailyHistory ?? []).isEmpty
    }
    /// Without local logs, a grid of dashes reads as broken. One quiet line states the scope instead.
    var claudeStatsUnavailable: some View {
        VStack(alignment: .leading, spacing: s(10)) {
            Rectangle().fill(rule).frame(height: s(0.5))
            HStack(alignment: .firstTextBaseline, spacing: s(12)) {
                if let resets = unusedResets { metadata("LIMIT RESETS", String(resets.count), labelSize: 10, valueSize: 16) }
                Text(AppText.value("LOCAL TOKENS", language)).font(sans(10, weight: .semibold)).tracking(s(0.6))
                    .foregroundStyle(muted)
                Spacer(minLength: s(8))
                let message = AppText.value(provider?.usage?.localStatus == .incomplete ? "Logs unavailable" : "No Code logs", language)
                Text(message).font(editorial(14, text: message)).foregroundStyle(muted)
            }.lineLimit(1).minimumScaleFactor(0.7)
        }
        .help(AppText.value("Token statistics are local Code logs, not account totals. Desktop: embedded Code logs and linked sessions. CLI / Other: remaining shared Code logs; unmarked Desktop sessions cannot be distinguished. Ordinary Desktop chats are excluded. Includes input, output and cache tokens. The chart shows the last 7 completed local days; LAST DAY is yesterday. Missing logs stay unavailable.", language))
    }
    @ViewBuilder var claudeStats: some View {
        if !hasClaudeLocalUsage && !(isClaudeMax && claudeFable != nil) {
            claudeStatsUnavailable
        } else {
            claudeStatsGrid
        }
    }
    var claudeStatsGrid: some View {
        HStack(alignment: .top, spacing: s(12)) {
            VStack(alignment: .leading, spacing: s(12)) {
                if let resets = unusedResets {
                    metadata("LIMIT RESETS", String(resets.count), labelSize: 10, valueSize: 16)
                } else {
                    metadata("7D TOTAL", claudeWeekTotal, labelSize: 10, valueSize: 16)
                }
                if isClaudeMax {
                    if let fable = claudeFable {
                        VStack(alignment: .leading, spacing: s(4)) {
                            metadata("FABLE WEEKLY", QuotaFormat.percentage(fable.remainingPercentage), labelSize: 10, valueSize: 16)
                            progressBar(fable.remainingPercentage, height: 6)
                        }
                    }
                } else {
                    metadata("PEAK DAY", provider?.usage?.peakDailyTokens.map(compactCount) ??
                        provider?.usage?.dailyHistory?.map(\.tokens).max().map(compactCount) ?? "—", labelSize: 10, valueSize: 16)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            Rectangle().fill(rule).frame(width: s(1), height: s(92))
            VStack(alignment: .leading, spacing: s(12)) {
                metadata("LOCAL TOKENS", provider?.usage?.totalTokens.map(compactCount) ?? "—", labelSize: 10, valueSize: 16)
                metadata("LAST DAY", claudeLastDay, labelSize: 10, valueSize: 16)
            }.frame(maxWidth: .infinity, alignment: .leading)
            sevenDayChart(provider?.usage?.dailyHistory ?? [])
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    @ViewBuilder var fullStats: some View {
        let days = provider?.usage?.dailyHistory ?? []
        if primary != nil && (unusedResets != nil || provider?.usage != nil) {
            HStack(alignment: .top, spacing: s(12)) {
                VStack(alignment: .leading, spacing: s(!showsFullProgress ? 17 : 12)) {
                    VStack(alignment: .leading, spacing: s(2)) {
                        if let resets = unusedResets { metadata("BANK RESET", String(resets.count), labelSize: 10, valueSize: 16); resetExpiryLine }
                        else { metadata("7D TOTAL", claudeWeekTotal, labelSize: 10, valueSize: 16) }
                    }.fixedSize(horizontal: false, vertical: true)
                    metadata("PEAK DAY", provider?.usage?.peakDailyTokens.map(compactCount) ??
                        days.map(\.tokens).max().map(compactCount) ?? "--", labelSize: 10, valueSize: 16)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Rectangle().fill(rule).frame(width: s(1), height: s(!showsFullProgress ? 108 : 92))
                VStack(alignment: .leading, spacing: s(!showsFullProgress ? 17 : 12)) {
                    VStack(alignment: .leading, spacing: s(2)) {
                        metadata("TOTAL TOKENS", provider?.usage?.totalTokens.map(compactCount) ?? "--", labelSize: 10, valueSize: 16)
                        // Keeps both columns' second figures level.
                        resetExpiryLine.hidden()
                    }.fixedSize(horizontal: false, vertical: true)
                    metadata("LAST DAY", provider?.usage?.lastDailyTokens.map(compactCount) ??
                        days.last.map { compactCount($0.tokens) } ?? "--", labelSize: 10, valueSize: 16)
                }.frame(maxWidth: .infinity, alignment: .leading)
                sevenDayChart(days)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
    @ViewBuilder var resetExpiryLine: some View {
        if let expiry = nextResetExpiry {
            HStack(alignment: .firstTextBaseline, spacing: s(4)) {
                Text(AppText.value("NEXT EXPIRY", language)).font(sans(9, weight: .semibold))
                Text(expiry).font(editorial(11, text: expiry))
            }.foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.7).frame(height: s(12))
        }
    }
    func dayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "MM/dd"
        return formatter.string(from: date)
    }
    func sevenDayChart(_ days: [UsageDay]) -> some View {
        let visibleDays = Array(days.sorted { $0.date < $1.date }.suffix(7))
        let observedMaximum = visibleDays.map(\.tokens).max() ?? 0
        let maximum = max(1, observedMaximum)
        return VStack(alignment: .leading, spacing: s(5)) {
            Text(AppText.value(isClaude ? (provider?.usage?.localScope == .claudeDesktop ? "7D DESKTOP CODE" : "7D CLI / OTHER") : "7D TOKENS", language)).font(sans(10, weight: .semibold))
                .foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.7)
            Text(days.isEmpty ? "--" : "MAX " + compactCount(observedMaximum))
                .font(sans(8)).foregroundStyle(muted)
            if days.isEmpty {
                Text(AppText.value(isClaude ? (provider?.usage?.localStatus == .incomplete ? "Logs unavailable" : "No Code logs") : "No history", language))
                    .font(sans(10)).foregroundStyle(muted)
                    .frame(height: s(62), alignment: .center)
            } else {
                GeometryReader { graph in
                    ZStack(alignment: .bottom) {
                        VStack {
                            Rectangle().fill(rule.opacity(0.65)).frame(height: s(0.5))
                            Spacer()
                            Rectangle().fill(rule.opacity(0.65)).frame(height: s(0.5))
                            Spacer()
                            Rectangle().fill(rule).frame(height: s(0.5))
                        }
                        HStack(alignment: .bottom, spacing: s(3)) {
                            ForEach(0..<(7 - visibleDays.count), id: \.self) { _ in
                                Color.clear.frame(maxWidth: .infinity)
                            }
                            ForEach(Array(visibleDays.enumerated()), id: \.offset) { index, day in
                                RoundedRectangle(cornerRadius: s(1.5))
                                    .fill(ink.opacity(index == visibleDays.count - 1 ? 0.8 : 0.48))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: max(s(2), graph.size.height * CGFloat(day.tokens) / CGFloat(maximum)))
                            }
                        }
                    }
                }.frame(height: s(secondary == nil ? 62 : 48))
                HStack {
                    if visibleDays.count > 1 { Text(dayLabel(visibleDays.first!.date)) }
                    Spacer(minLength: 0)
                    Text(dayLabel(visibleDays.last!.date))
                }.font(sans(8)).foregroundStyle(muted)
            }
        }
    }
}
