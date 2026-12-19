import SwiftUI
import QuotaCore

/// Wording, dates and figures for the windows, in the app's own language.
struct WindowText {
    let language: AppLanguage
    func callAsFunction(_ key: String) -> String { AppText.value(key, language) }
    func callAsFunction(_ key: String, _ values: CVarArg...) -> String { String(format: AppText.value(key, language), arguments: values) }
    var locale: Locale { Locale(identifier: language.localeIdentifier) }

    func date(_ date: Date, _ pattern: String) -> String {
        let formatter = DateFormatter(); formatter.locale = locale; formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
    /// The time today, or with the date on any other day.
    func clock(_ date: Date) -> String { self.date(date, Calendar.current.isDateInToday(date) ? "HH:mm" : "MM/dd HH:mm") }
    func ago(_ date: Date, now: Date) -> String {
        guard now.timeIntervalSince(date) >= 60 else { return self("Just now") }
        let formatter = RelativeDateTimeFormatter(); formatter.locale = locale
        return formatter.localizedString(for: date, relativeTo: now)
    }
    func duration(_ seconds: TimeInterval) -> String {
        var calendar = Calendar.current; calendar.locale = locale
        let formatter = DateComponentsFormatter(); formatter.calendar = calendar; formatter.unitsStyle = .full
        return formatter.string(from: seconds) ?? ""
    }
    func tokens(_ value: Int64) -> String {
        let number = Double(value)
        for (size, suffix, digits) in [(1e9, "B", 2), (1e6, "M", 1), (1e3, "K", 0)] where number >= size { return String(format: "%.\(digits)f%@", number / size, suffix) }
        return String(value)
    }
    /// "5-hour quota", or with its model family when a service has several pools.
    func window(_ window: QuotaWindowPresentation, of source: SourcePresentation) -> String {
        let span = window.span == .fiveHour ? self("5-hour quota") : window.span == .weekly ? self("Weekly quota") : self(window.name)
        guard let matrix = source.matrix, let family = matrix.families.first(where: { family in matrix.windows.contains { matrix.item(family, $0)?.id == window.id } }) else { return span }
        return family + " · " + span
    }
}

extension SnapshotController {
    /// The published figures of a source, or an empty stand-in while it has none.
    func quota(_ id: String) -> ProviderQuota {
        if let provider = snapshot?.providers.first(where: { $0.id == id }) { return provider }
        let account = accounts.first { $0.sourceID == id }
        var value = ProviderQuota(id: id, displayName: providerBaseName(id), planName: account?.plan, limits: [], lastUpdated: .distantPast)
        value.displayPreference = platform.preference(id)
        if let account {
            value.account = account.presentation(currentIdentity: currentCodexIdentity)
            value.accountLabel = AccountLabel.masked(account.email)
            value.products = [ProductQuota(id: account.productID, providerID: account.providerID, displayName: account.descriptor.displayName, meters: [], at: .distantPast)]
        }
        return value
    }
    /// Every connected source in display order.
    func sources(now: Date) -> [SourcePresentation] { connectedSources.map { SourcePresentation(quota($0), now: now) } }

    func binding<T>(platform path: WritableKeyPath<PlatformPreferences, T>) -> Binding<T> {
        Binding(get: { self.platform[keyPath: path] }, set: { var next = self.platform; next[keyPath: path] = $0; self.savePlatform(next) })
    }
    func binding<T>(preferences path: WritableKeyPath<AmbientPreferences, T>) -> Binding<T> {
        Binding(get: { self.preferences[keyPath: path] }, set: { var next = self.preferences; next[keyPath: path] = $0; self.savePreferences(next) })
    }
    func binding<T>(source id: String, _ path: WritableKeyPath<ProviderDisplayPreference, T>) -> Binding<T> {
        Binding(get: { self.platform.preference(id)[keyPath: path] }, set: { value in
            var next = self.platform, preference = next.preference(id)
            preference[keyPath: path] = value; next.display[id] = preference; self.savePlatform(next)
        })
    }
}

/// Service name in serif, account name in italic serif, sign-in name below: the panel's typography.
struct SourceTitle: View {
    let source: SourcePresentation
    var label: String?
    var size: CGFloat = 14
    /// Under its service's heading, where the account name is enough.
    var grouped = false
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Group {
                if grouped, let nickname = source.nickname { Text(nickname).italic() }
                else if let nickname = source.nickname {
                    Text("\(Text(source.title)) \(Text(nickname).font(.system(size: size * 0.86, design: .serif)).italic())")
                } else { Text(source.title) }
            }.font(.system(size: size, design: .serif)).lineLimit(1).minimumScaleFactor(0.8)
            if let label { Text(label).font(.system(size: size > 20 ? 12 : 10)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
        }
    }
}
/// The service mark, or the signed-in check for an account below its service's heading.
struct SourceLeading: View {
    let source: SourcePresentation
    let grouped: Bool
    var body: some View {
        Group {
            if grouped { Image(systemName: "checkmark").font(.system(size: 9, weight: .semibold)).opacity(source.isCurrentLogin == true ? 0.85 : 0) }
            else { ServiceMark(familyID: source.familyID) }
        }.frame(width: 16).accessibilityHidden(true)
    }
}
struct QuotaBar: View {
    let remaining: Double
    var tint: Color?
    var height: CGFloat = 3
    var track = Color.primary.opacity(0.12)
    var body: some View {
        GeometryReader { bounds in
            Capsule().fill(track).overlay(alignment: .leading) {
                Capsule().fill(tint ?? Color.primary.opacity(0.85)).frame(width: bounds.size.width * remaining / 100)
            }
        }.frame(height: height).accessibilityHidden(true)
    }
}
/// A service's own colours, only where a service is being chosen.
struct ServiceLogo: View {
    let id: String
    let name: String
    var size: CGFloat = 26
    private var asset: (name: String, template: Bool, inset: CGFloat)? {
        if id == "kimi" { return ("ProviderKimiApp", false, 0) }
        if id == "glm" { return ("ProviderGLMApp", false, 0) }
        let asset = ["engine-openai", "engine-azureopenai"].contains(id) ? "ProviderOpenAI" : ProviderCatalog.providers.first { $0.id == id }?.asset
        return asset.map { $0 == "ProviderOpenAI" ? ($0, true, 0.19) : ($0 + "Color", false, 0.19) }
    }
    var body: some View {
        Group {
            if let asset { Image(asset.name).resizable().renderingMode(asset.template ? .template : .original).scaledToFit().padding(size * asset.inset) }
            else { Text(String(name.prefix(1))).font(.system(size: size * 0.5, weight: .semibold)).foregroundStyle(.secondary) }
        }.frame(width: size, height: size).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6)).accessibilityHidden(true)
    }
}
/// Keeps long explanations out of the page until someone asks.
struct InfoButton: View {
    let text: String
    @State private var shown = false
    var body: some View {
        Button { shown.toggle() } label: { Image(systemName: "info.circle").font(.system(size: 11)).foregroundStyle(.tertiary).padding(3).contentShape(Rectangle()) }
            .buttonStyle(.plain).padding(-3).accessibilityLabel(text)
            .popover(isPresented: $shown, arrowEdge: .bottom) {
                Text(text).font(.system(size: 12)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).frame(width: 280, alignment: .leading).padding(14)
            }
    }
}
struct InfoLabel: View {
    let title: String
    let info: String
    var body: some View { HStack(spacing: 5) { Text(title); InfoButton(text: info) } }
}
