import SwiftUI
import QuotaCore

extension QuotaTone {
    /// Nil keeps the surface's own ink: only figures that need attention are coloured.
    func color(_ scheme: ColorScheme) -> Color? {
        switch self {
        case .critical: scheme == .dark ? Color(red: 1.0, green: 0.45, blue: 0.42) : Color(red: 0.80, green: 0.14, blue: 0.14)
        case .caution: scheme == .dark ? Color(red: 1.0, green: 0.70, blue: 0.34) : Color(red: 0.74, green: 0.36, blue: 0.0)
        case .normal, .unknown: nil
        }
    }
}

/// One source on one line: who it is, and how its short and long windows stand.
struct MenuSourceRow: View {
    static let cellWidth: CGFloat = 88
    static let cellSpacing: CGFloat = 12
    /// Space right of the columns, so headings line up with them.
    static let trailingInset: CGFloat = 26

    let source: SourcePresentation
    var grouped = false
    var selected = false
    /// Another saved Codex account that could become the signed-in one.
    var switchable = false
    /// Shown in place of the figures while this account is being switched to.
    var progress: String?
    let language: AppLanguage
    var open: () -> Void = {}
    var switchAccount: () -> Void = {}
    @Environment(\.colorScheme) private var scheme
    @State private var hovering = false
    private func t(_ key: String) -> String { AppText.value(key, language) }
    private var asset: String? { ProviderCatalog.providers.first { $0.id == source.familyID }?.asset }

    var body: some View {
        HStack(spacing: 8) {
            leading.frame(width: 16)
            name.frame(maxWidth: .infinity, alignment: .leading)
            figures
            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary)
                .frame(width: 8).accessibilityHidden(true)
        }
        .padding(.horizontal, 10).frame(height: MenuPanelMetrics.rowHeight)
        .background(Color.primary.opacity(selected ? 0.10 : hovering ? 0.06 : 0), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, open)
        .accessibilityActions { if switchable { Button(t("Switch Codex Account"), action: switchAccount) } }
    }

    /// The service mark, the signed-in check, or, under the pointer, the switch button.
    @ViewBuilder private var leading: some View {
        if switchable, hovering || selected {
            Button(action: switchAccount) {
                Image(systemName: "arrow.left.arrow.right").font(.system(size: 10, weight: .semibold))
                    .frame(width: 24, height: 24).background(Color.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).help(t("Switch Codex Account"))
        } else if grouped {
            Image(systemName: "checkmark").font(.system(size: 10, weight: .semibold))
                .opacity(source.isCurrentLogin == true ? 0.85 : 0).help(t("Current account"))
        } else { ServiceMark(familyID: source.familyID) }
    }
    private var name: some View {
        VStack(alignment: .leading, spacing: 1) {
            Group {
                if grouped { Text(source.nickname ?? source.title).italic() }
                else if let nickname = source.nickname {
                    Text("\(Text(source.title)) \(Text(nickname).font(.system(size: 12, design: .serif)).italic())")
                } else { Text(source.title) }
            }.font(.system(size: 14, design: .serif)).lineLimit(1).minimumScaleFactor(0.7)
            if let detail = source.accountLabel ?? source.rowFamily {
                Text(detail).font(.system(size: 10)).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle).minimumScaleFactor(0.85)
            }
        }
    }
    @ViewBuilder private var figures: some View {
        if let progress {
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text(t(progress)).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            }
        } else {
            switch source.status {
            case .signInRequired:
                Label(t("Sign In Required"), systemImage: "person.crop.circle.badge.exclamationmark")
                    .font(.system(size: 10, weight: .medium)).foregroundStyle(QuotaTone.caution.color(scheme) ?? .primary).lineLimit(1)
            case .empty(let reason):
                Text(t(reason)).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            case .live, .stale:
                values.opacity(source.isStale ? 0.5 : 1).help(staleHelp)
            }
        }
    }
    private var staleHelp: String {
        guard case .stale(let date) = source.status else { return "" }
        return t("LAST UPDATED") + " " + (date.map(Self.clock(language)) ?? "—")
    }
    @ViewBuilder private var values: some View {
        let windows = source.rowWindows
        let gap = Color.clear.frame(width: Self.cellWidth, height: 1)
        HStack(spacing: Self.cellSpacing) {
            if windows.isEmpty {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(source.headline ?? "—").font(.system(size: 16, design: .serif)).monospacedDigit().lineLimit(1)
                    Text(t(source.headlineLabel)).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                }
            } else if windows.count == 1 {
                // A lone window sits under the column it belongs to.
                if windows[0].span == .weekly { gap; cell(windows[0]) } else { cell(windows[0]); gap }
            } else { ForEach(windows) { cell($0) } }
        }
    }
    private func cell(_ window: QuotaWindowPresentation) -> some View {
        // Colour belongs to the fact it describes: the figure and bar when little is left,
        // only the projected time when the pace is the problem.
        let tint = QuotaTone(remaining: window.remaining).color(scheme)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(QuotaFormat.percentage(window.remaining)).font(.system(size: 16, design: .serif)).monospacedDigit()
                    .lineLimit(1).fixedSize().contentTransition(.numericText())
                Spacer(minLength: 0)
                if case .runsOut(let date) = window.pace {
                    HStack(spacing: 2) {
                        Image(systemName: "hourglass").font(.system(size: 8, weight: .semibold))
                        Text(Self.short(language)(date)).font(.system(size: 10, weight: .medium)).monospacedDigit()
                    }.foregroundStyle(window.tone.color(scheme) ?? .primary).fixedSize()
                } else {
                    if tint != nil { Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 8)) }
                    if let reset = window.resetAt {
                        Text(Self.short(language)(reset)).font(.system(size: 10)).monospacedDigit().lineLimit(1).opacity(tint == nil ? 0.6 : 1)
                    }
                }
            }.foregroundStyle(tint ?? .primary)
            GeometryReader { bounds in
                Capsule().fill(Color.primary.opacity(0.14)).overlay(alignment: .leading) {
                    Capsule().fill(tint ?? Color.primary.opacity(0.85)).frame(width: bounds.size.width * window.remaining / 100)
                }
            }.frame(height: 3)
        }.frame(width: Self.cellWidth).help(describe(window))
    }
    private func describe(_ window: QuotaWindowPresentation) -> String {
        var parts = [t(window.name) + " " + QuotaFormat.percentage(window.remaining)]
        if case .runsOut(let date) = window.pace { parts.append(String(format: t("Out by %@"), Self.clock(language)(date))) }
        if let reset = window.resetAt { parts.append(t("RESET") + " " + Self.clock(language)(reset)) }
        return parts.joined(separator: " · ")
    }
    private var accessibilitySummary: String {
        var parts = [source.title, source.nickname, source.accountLabel].compactMap { $0 }
        if source.isCurrentLogin == true { parts.append(t("Current account")) }
        switch source.status {
        case .signInRequired: parts.append(t("Sign In Required"))
        case .empty(let reason): parts.append(t(reason))
        case .live, .stale:
            if source.isStale { parts.append(t("Stale")) }
            parts += source.rowWindows.isEmpty ? [t(source.headlineLabel) + " " + (source.headline ?? "—")] : source.rowWindows.map(describe)
        }
        return parts.joined(separator: ", ")
    }
    /// Within a day the hour matters; beyond that the date does.
    private static func short(_ language: AppLanguage) -> (Date) -> String {
        { format($0, language, $0.timeIntervalSinceNow < 86_400 ? "HH:mm" : "MM/dd") }
    }
    private static func clock(_ language: AppLanguage) -> (Date) -> String {
        { format($0, language, Calendar.current.isDateInToday($0) ? "HH:mm" : "MM/dd HH:mm") }
    }
    private static func format(_ date: Date, _ language: AppLanguage, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.localeIdentifier); formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

/// A service's monochrome logo, or a neutral mark when it has none.
struct ServiceMark: View {
    let familyID: String
    var size: CGFloat = 14
    private final class Anchor {}
    var body: some View {
        Group {
            if let asset = ProviderCatalog.providers.first(where: { $0.id == familyID })?.asset {
                Image(asset, bundle: Bundle(for: Anchor.self)).resizable().renderingMode(.template).scaledToFit().frame(width: size, height: size)
            } else { Image(systemName: "circle.hexagongrid").font(.system(size: size * 0.86)) }
        }.accessibilityHidden(true)
    }
}
