import SwiftUI
import QuotaCore

// Pieces every card layout is built from.
extension ProviderCard {
    var compactCodex: Bool { composition == .compact && ["codex", "claude-code"].contains(provider?.baseProviderID ?? "") }

    func header(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: s(3)) {
        HStack(alignment: .top, spacing: s(6)) {
            ProviderAccountHeader(provider: provider, titleSize: composition == .full ? 31 : compactCodex ? 12 : 14, scale: layoutScale)
            Spacer(minLength: s(2))
            if compactCodex, showsHeaderStatus {
                VStack(alignment: .trailing, spacing: s(1)) {
                    Text(headerLabel).font(sans(7, weight: .semibold)).tracking(s(0.2))
                    Text(headerTime()).font(editorial(9.5, text: headerTime()))
                }.foregroundStyle(headerStatusColor).lineLimit(1).minimumScaleFactor(0.75)
                    .frame(width: s(65), alignment: .trailing)
                    .offset(y: s(-2))
            } else if showsHeaderStatus && !compact {
                if density == .medium || density == .menuHero || density == .ambientRail {
                    HStack(alignment: .firstTextBaseline, spacing: s(5)) {
                        Text(headerLabel).font(sans(7.5, weight: .semibold)).tracking(s(0.3))
                        Text(headerTime()).font(editorial(13, text: headerTime()))
                    }.foregroundStyle(headerStatusColor).lineLimit(1).minimumScaleFactor(0.7)
                } else {
                    VStack(alignment: .trailing, spacing: s(2)) {
                        Text(headerLabel).font(sans(13, weight: .semibold)).tracking(s(0.8))
                        Text(headerTime()).font(editorial(22, text: headerTime()))
                    }.foregroundStyle(headerStatusColor).lineLimit(1).minimumScaleFactor(0.72)
                }
            }
        }
        if compact && !compactCodex, showsHeaderStatus {
            Text(headerLabel + "  " + headerTime())
                .font(sans(8, weight: .medium)).foregroundStyle(headerStatusColor)
                .lineLimit(1).minimumScaleFactor(0.8).monospacedDigit()
        }
        }
    }
    func metricBlock(_ size: ProviderCardDensity) -> some View {
        VStack(alignment: .leading, spacing: s(-3)) {
            if let metric, size == .compact, primary != nil || isClaude {
                Text(metric).font(.system(size: s(compactCodex ? 48 : 52), weight: .regular, design: .serif))
                    .foregroundStyle(tint(primary?.remainingPercentage, else: ink))
                    .opacity(valueOpacity)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(height: s(compactCodex ? 48 : 52), alignment: .leading)
                    .contentTransition(.numericText())
                Text(primaryLabel).font(editorial(compactCodex ? 14 : 16, text: primaryLabel))
                    .foregroundStyle(muted)
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(height: s(compactCodex ? 16 : 18), alignment: .leading)
            } else if let metric {
                Text(metric).font(ProviderCardTokens.metric(size, scale: layoutScale, oneWindow: composition == .full ? !showsFullProgress : secondary == nil, language: language)).lineLimit(1)
                    .foregroundStyle(tint(primary?.remainingPercentage, else: ink))
                    .opacity(valueOpacity)
                    .minimumScaleFactor(metric.count > 8 ? 0.25 : 0.48)
                    .contentTransition(.numericText())
                Text(primaryLabel).font(editorial(isClaude && (size == .full || size == .ambientHero) ? 20 : size == .compact ? 20 : size == .full || size == .ambientHero ? (showsFullProgress ? 32 : 38) : 15, text: primaryLabel))
                    .foregroundStyle(muted)
                    .lineLimit(1).minimumScaleFactor(0.65)
            } else {
                let message = AppText.value(provider?.health?.state == .authenticationRequired ? "Authentication required" : "No data yet", language)
                Text(message)
                    .font(editorial(size == .compact ? 17 : 23, text: message))
                    .lineLimit(2).minimumScaleFactor(0.7)
                if let reason = provider?.health?.reason {
                    Text(AppText.value(reason, language)).font(sans(10)).foregroundStyle(muted).lineLimit(1)
                }
            }

        }
    }
    func metadata(_ label: String, _ value: String, small: Bool = false,
                          labelSize: CGFloat? = nil, valueSize: CGFloat? = nil, gap: CGFloat? = nil) -> some View {
        VStack(alignment: .leading, spacing: s(gap ?? (density == .compact && showsSecondaryProgress && !compactCodex ? 4 : 2))) {
            Text(AppText.value(label, language)).font(sans(labelSize ?? (small ? 9 : 12), weight: .semibold)).tracking(s(0.6))
                .foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.72)
            Text(AppText.value(value, language)).font(editorial(valueSize ?? (small ? 15 : 20), text: AppText.value(value, language)))
                .lineLimit(1).minimumScaleFactor(0.72)
        }
    }
    func mediumStatRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: s(8)) {
            Text(AppText.value(label, language)).font(sans(11, weight: .semibold))
                .foregroundStyle(muted).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: s(8))
            Text(AppText.value(value, language)).font(editorial(12, text: AppText.value(value, language)))
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }
    func progressBar(_ value: Double, height: CGFloat) -> some View {
        GeometryReader { bounds in
            Capsule().fill(track)
                .overlay(alignment: .leading) {
                    Capsule().fill(tint(value, else: accent).opacity(valueOpacity))
                        .frame(width: max(0, bounds.size.width * min(100, max(0, value)) / 100))
                }
        }.frame(height: s(height))
    }
    func limitRow(compact: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: s(compact ? 4 : 6)) {
            if let limit = progressLimit {
                HStack(alignment: .firstTextBaseline, spacing: s(3)) {
                    Text(AppText.value(isClaude ? "WEEKLY ALL" : (limit.windowDuration == 18_000 ? "5-HOUR" : limit.displayName.uppercased()) + (compact ? "" : " LIMIT"), language)
                         + (isClaude && !compact && limit.resetAt != nil ? "  ·  " + AppText.value("RESET", language) + " " + claudeDate(limit.resetAt) : ""))
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: s(3))
                    Text(QuotaFormat.percentage(limit.remainingPercentage) + (compact || isClaude ? "" : " " + AppText.value("Remaining", language)))
                        .font(sans(compact ? 9 : 10, weight: .semibold))
                }.font(sans(compact ? 9 : 10, weight: .semibold)).tracking(s(0.5)).foregroundStyle(muted)
                progressBar(limit.remainingPercentage, height: compact ? 6 : density == .medium ? 7 : density == .ambientRail ? 10 : 8)
            }
        }
    }
}
