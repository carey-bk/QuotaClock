import SwiftUI
import QuotaCore

// The compact, medium and full layouts, plus DeepSeek's balance card.
extension ProviderCard {
    var todayTokensText: String {
        todayMeter("local.today.tokens").map { compactCount(NSDecimalNumber(decimal: $0.value).int64Value) } ?? "—"
    }
    var todayCostText: String {
        todayMeter("local.today.cny").map { $0.formattedValue } ?? "—"
    }
    var deepSeekContent: some View {
        let compact = composition == .compact
        let full = composition == .full
        return VStack(alignment: .leading, spacing: s(full ? 10 : 2)) {
            header(compact: compact)
            Spacer(minLength: 0)
            Text(metric ?? "—")
                .font(.system(size: s(compact ? 34 : full ? 72 : 42), design: .serif))
                .lineLimit(1).minimumScaleFactor(0.5)
            Text(primaryLabel).font(editorial(compact ? 16 : full ? 26 : 17, text: primaryLabel))
                .foregroundStyle(muted)
            Spacer(minLength: 0)
            Color.clear.frame(height: s(0.5))
            Text(AppText.value("Usage Today · DSH", language))
                .font(sans(compact ? 8 : full ? 11 : 9, weight: .semibold))
                .foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.7)
            HStack(alignment: .top, spacing: s(compact ? 8 : 24)) {
                metadata("Tokens", todayTokensText, small: true, labelSize: compact ? 7 : full ? 10 : 8, valueSize: compact ? 13 : full ? 28 : 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                metadata("Estimated CNY", todayCostText, small: true, labelSize: compact ? 7 : full ? 10 : 8, valueSize: compact ? 13 : full ? 28 : 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if full, let balance, balance.toppedUp != nil || balance.granted != nil {
                Color.clear.frame(height: s(12.5))
                HStack(spacing: s(24)) {
                    if let topped = balance.toppedUp { metadata("TOPPED UP", balance.formatted(topped)).frame(maxWidth: .infinity, alignment: .leading) }
                    if let granted = balance.granted { metadata("GRANTED", balance.formatted(granted)).frame(maxWidth: .infinity, alignment: .leading) }
                }
            }
        }.padding(s(compact ? 14 : full ? 20 : 12))
            .help(AppText.value("Local DSH records only; not account-wide billing. Missing records are not zero usage.", language))
    }
    var compactContent: some View {
        VStack(alignment: .leading, spacing: s(showsSecondaryProgress ? 2 : 7)) {
            header(compact: true)
            Spacer(minLength: 0)
            metricBlock(.compact).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if showsSecondaryProgress { limitRow(compact: true) }
            if let support = supportingMeters.first { metadata(support.displayName, support.formattedValue, small: true) }
            if isClaude {
                HStack(alignment: .top, spacing: s(10)) {
                    metadata("WEEKLY RESET", claudeDate(claudeWeekly?.resetAt, short: true), small: true, labelSize: 7, valueSize: 11)
                    Rectangle().fill(rule).frame(width: s(1), height: s(23))
                    metadata("PLAN", provider?.planName ?? "—", small: true, labelSize: 7, valueSize: 11)
                }.padding(.top, s(3))
            } else if unusedResets != nil || provider?.planName != nil {
                HStack(alignment: .top, spacing: s(10)) {
                    if let resets = unusedResets { metadata("BANK RESET", "\(resets.count)", small: true, labelSize: showsSecondaryProgress ? 8 : 9, valueSize: showsSecondaryProgress ? 13 : 15) }
                    if unusedResets != nil && provider?.planName != nil {
                        Rectangle().fill(rule).frame(width: s(1), height: s(compactCodex ? 23 : showsSecondaryProgress ? 27 : 28))
                    }
                    if let plan = provider?.planName { metadata("PLAN", plan, small: true, labelSize: showsSecondaryProgress ? 8 : 9, valueSize: showsSecondaryProgress ? 13 : 15) }
                }.padding(.top, s(compactCodex ? 3 : showsSecondaryProgress ? 5 : 0))
            }
        }.padding(.horizontal, s(14)).padding(.vertical, s(compactCodex ? 15 : showsSecondaryProgress ? 10 : 14))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    var mediumContent: some View {
        VStack(alignment: .leading, spacing: s(3)) {
            header(compact: false)
            if metric == nil {
                metricBlock(.medium).frame(maxWidth: .infinity, alignment: .leading)
            } else if wideBalance {
                metricBlock(.medium).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .top, spacing: s(12)) {
                    metricBlock(.medium).frame(maxWidth: .infinity, alignment: .leading)
                    Rectangle().fill(rule).frame(width: s(1), height: s(63))
                    VStack(alignment: .leading, spacing: s(nextResetExpiry == nil || isClaude ? 4 : 1)) {
                        if isClaude {
                            mediumStatRow("PLAN", provider?.planName ?? "—")
                            mediumStatRow("WEEK RESET", claudeDate(claudeWeekly?.resetAt))
                            if let fable = claudeFable { mediumStatRow("FABLE WEEKLY", QuotaFormat.percentage(fable.remainingPercentage)) }
                            else if let pace = paceShort(claudeSession) { mediumStatRow("PACE", pace) }
                            else if hasClaudeLocalUsage { mediumStatRow("7D TOTAL", claudeWeekTotal) }
                            else if let resets = unusedResets { mediumStatRow("LIMIT RESETS", String(resets.count)) }
                        } else if let plan = provider?.planName { mediumStatRow("PLAN", plan) }
                        if isClaude { EmptyView() } else if unusedResets != nil || provider?.usage != nil {
                            if let resets = unusedResets { mediumStatRow("BANK RESET", String(resets.count)) } else { mediumStatRow("7D TOTAL", claudeWeekTotal) }
                            if let expiry = nextResetExpiry { mediumStatRow("NEXT EXPIRY", expiry) }
                            mediumStatRow("LAST DAY", provider?.usage?.lastDailyTokens.map(compactCount) ?? "--")
                        } else if let available = provider?.balanceAvailable {
                            mediumStatRow("AVAILABLE", available ? "Yes" : "No")
                        } else if !supportingMeters.isEmpty {
                            ForEach(Array(supportingMeters.prefix(3))) { meter in
                                mediumStatRow(meter.displayName, meter.formattedValue)
                            }
                        } else if let product = provider?.selectedProduct {
                            mediumStatRow("Products", product.displayName)
                            if let unit = provider?.primaryMeter?.unit { mediumStatRow("Usage", unit) }
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, s(4))
            }
            if progressLimit != nil {
                limitRow().padding(.top, s(3))
                    .offset(y: density == .medium ? (provider?.baseProviderID == "codex" ? 4 : 2) : 0)
            } else if let balance {
                if provider?.id == "deepseek" { todayUsage } else { HStack(spacing: s(16)) {
                    if let topped = balance.toppedUp { metadata("TOPPED UP", balance.formatted(topped), small: true, valueSize: 12) }
                    if let granted = balance.granted { metadata("GRANTED", balance.formatted(granted), small: true, valueSize: 12) }
                } }
            }
        }.padding(.horizontal, s(12)).padding(.top, s(16)).padding(.bottom, s(8))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    func todayMeter(_ id: String) -> Meter? {
        provider?.selectedProduct?.meters.first { $0.id == id && ($0.resetAt ?? .distantPast) > Date() }
    }
    var todayUsage: some View {
        HStack(alignment: .top, spacing: s(16)) {
            metadata("Usage Today · DSH", todayMeter("local.today.tokens").map { compactCount(NSDecimalNumber(decimal: $0.value).int64Value) + " tokens" } ?? "—", small: true, valueSize: 12)
            metadata("Estimated CNY · DSH", todayMeter("local.today.cny").map { "≈" + $0.formattedValue } ?? "—", small: true, valueSize: 12)
        }.help(AppText.value("Local DSH records only; not account-wide billing. Missing records are not zero usage.", language))
    }
    var fullContent: some View {
        VStack(alignment: .leading, spacing: s(8)) {
            header(compact: false)
            Spacer(minLength: 0)
            if metric == nil {
                metricBlock(.full).frame(maxWidth: s(230), alignment: .leading)
            } else if !isClaude && (wideBalance || (primary == nil && provider?.planName == nil && provider?.balanceAvailable == nil)) {
                metricBlock(.full).frame(maxWidth: .infinity, alignment: .leading)
                if let available = provider?.balanceAvailable { metadata("AVAILABLE", available ? "Yes" : "No") }
            } else {
                GeometryReader { available in
                    let leftWidth = min(s(176), max(s(146), available.size.width * 0.5))
                    HStack(alignment: .top, spacing: s(12)) {
                        metricBlock(.full).frame(width: leftWidth, alignment: .leading).layoutPriority(1)
                        Rectangle().fill(rule).frame(width: s(1), height: s(!showsFullProgress ? 106 : 94))
                        VStack(alignment: .leading, spacing: s(7)) {
                            if isClaude { metadata("PLAN", provider?.planName ?? "—", labelSize: 10, valueSize: 24) }
                            else if let plan = provider?.planName { metadata("PLAN", plan, labelSize: 10, valueSize: 24) }
                            if let available = provider?.balanceAvailable { metadata("AVAILABLE", available ? "Yes" : "No") }
                            if primary != nil {
                                Text(statusCopy).font(editorial(13, text: statusCopy)).italic()
                                    .foregroundStyle(muted).lineLimit(4)
                                    .minimumScaleFactor(0.82)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, s(6))
                    }
                }.frame(height: s(!showsFullProgress ? 132 : 112))
            }
            if showsFullProgress {
                limitRow()
            }
            Spacer(minLength: 0)
            if provider?.id == "deepseek" { todayUsage }
            if let balance, primary == nil {
                HStack(spacing: s(16)) {
                    if let topped = balance.toppedUp { metadata("TOPPED UP", balance.formatted(topped)) }
                    if let granted = balance.granted { metadata("GRANTED", balance.formatted(granted)) }
                }
            } else {
                if isClaude { claudeStats } else { fullStats }
            }
            if !supportingMeters.isEmpty {
                HStack(alignment: .top, spacing: s(12)) {
                    ForEach(Array(supportingMeters.prefix(3))) { meter in
                        metadata(meter.displayName, meter.formattedValue, small: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else if primary == nil && balance == nil, let meter = provider?.primaryMeter {
                metadata(meter.displayName, meter.unit ?? meter.label)
            }
            if let products = provider?.products, products.count > 1,
               let other = products.first(where: { $0.id != provider?.selectedProduct?.id && $0.primary() != nil }), let meter = other.primary() {
                mediumStatRow(other.displayName, meter.formattedValue)
            }
        }.padding(s(20)).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
