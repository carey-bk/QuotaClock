import SwiftUI
import QuotaCore

/// Wording, dates and figures for the windows, in the app's own language.
struct WindowText: Equatable {
    let language: AppLanguage
    func callAsFunction(_ key: String) -> String { AppText.value(key, language) }
    func callAsFunction(_ key: String, _ values: CVarArg...) -> String { String(format: AppText.value(key, language), arguments: values) }
    var locale: Locale { Locale(identifier: language.localeIdentifier) }

    func date(_ date: Date, _ pattern: String) -> String { Self.formatter(language.localeIdentifier, pattern).string(from: date) }
    /// Making a formatter takes far longer than using it, and charts and lists need the same few over and over.
    private static func formatter(_ locale: String, _ pattern: String) -> DateFormatter {
        let key = "QuotaClock.date.\(locale).\(pattern)" as NSString, kept = Thread.current.threadDictionary
        let formatter = kept[key] as? DateFormatter ?? DateFormatter()
        if kept[key] == nil { formatter.locale = Locale(identifier: locale); formatter.dateFormat = pattern; kept[key] = formatter }
        if formatter.timeZone != .current { formatter.timeZone = .current }
        return formatter
    }
    /// The time today, or with the date on any other day.
    func clock(_ date: Date) -> String { self.date(date, Calendar.current.isDateInToday(date) ? "HH:mm" : "MM/dd HH:mm") }
    func ago(_ date: Date, now: Date) -> String {
        guard now.timeIntervalSince(date) >= 60 else { return self("Just now") }
        let formatter = RelativeDateTimeFormatter(); formatter.locale = locale
        return formatter.localizedString(for: date, relativeTo: now)
    }
    func updated(_ date: Date, now: Date) -> String { now.timeIntervalSince(date) < 60 ? self("Updated just now") : self("Updated %@", ago(date, now: now)) }
    func duration(_ seconds: TimeInterval) -> String {
        var calendar = Calendar.current; calendar.locale = locale
        let formatter = DateComponentsFormatter(); formatter.calendar = calendar; formatter.unitsStyle = .full
        return formatter.string(from: seconds) ?? ""
    }
    /// "1 day", "24 days".
    func days(_ count: Int) -> String {
        var calendar = Calendar.current; calendar.locale = locale
        let formatter = DateComponentsFormatter(); formatter.calendar = calendar; formatter.unitsStyle = .full; formatter.allowedUnits = [.day]
        return formatter.string(from: DateComponents(day: count)) ?? String(count)
    }
    func tokens(_ value: Int64) -> String {
        let number = Double(value)
        for (size, suffix, digits) in [(1e9, "B", 2), (1e6, "M", 1), (1e3, "K", 0)] where number >= size { return String(format: "%.\(digits)f%@", number / size, suffix) }
        return String(value)
    }
    /// Formats API-equivalent USD using `$` (never converted to other currencies). Appends `+` when unpriced tokens remain.
    func usd(_ value: Double, incomplete: Bool = false, compact: Bool = false, approx: Bool = false) -> String {
        guard value.isFinite, value >= 0 else { return "—" }
        let plus = incomplete ? "+" : ""
        let prefix = approx ? "≈ " : ""
        if value > 0, value < 0.01 { return prefix + "<$0.01" + plus }
        let wholeThreshold = compact ? 100.0 : 1_000.0
        let digits = value >= wholeThreshold ? 0 : 2
        let formatted = value.formatted(.currency(code: "USD").locale(Locale(identifier: "en_US")).precision(.fractionLength(digits)))
        return prefix + formatted + plus
    }
    func cost(_ estimate: CostEstimate, compact: Bool = false, approx: Bool = false) -> String {
        guard estimate.usd > 0 else { return "—" }
        return usd(estimate.usd, incomplete: estimate.isIncomplete, compact: compact, approx: approx)
    }
    /// "5-hour quota", or with its model family when a service has several pools.
    func window(_ window: QuotaWindowPresentation, of source: SourcePresentation) -> String {
        let span = window.span == .fiveHour ? self("5-hour quota") : window.span == .weekly ? self("Weekly quota") : self(window.name)
        guard let matrix = source.matrix, let family = matrix.families.first(where: { family in matrix.windows.contains { matrix.item(family, $0)?.id == window.id } }) else { return span }
        return family + " · " + span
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

/// One quiet colour for each AI, only for charts that show several at once. It is the same in each of them, whatever
/// the rank. A chart of one AI has nothing to tell apart and stays grey. Claude wears the terracotta of its own brand,
/// clear of the orange and red of a low quota. Each set was checked so that any two can be told apart with colour-blind
/// eyes as well, which is why the green leans to blue; check again before changing one.
enum ServiceInk {
    private static let light: [UInt32] = [0x37A585, 0xD97757, 0x346FAA, 0xA284CF]
    private static let dark: [UInt32] = [0x3A9371, 0xC96442, 0x4DA6D8, 0x6D6AB3]
    static let alone = Color.primary.opacity(0.5)
    /// For widgets that the system colours itself. There each place has its own grey, every step clearly apart.
    private static let strengths = [0.92, 0.58, 0.32, 0.14]
    private static let places = ["codex": 0, "claude-code": 1, "antigravity": 2, "gemini": 2, "deepseek": 3]
    /// Services without a colour of their own take one that no connected service uses. What is left stays grey.
    private static func place(_ id: String, among services: [String]) -> Int? {
        let taken = Set(services.compactMap { places[$0] }), free = light.indices.filter { !taken.contains($0) }
        let rest = services.filter { places[$0] == nil }.sorted()
        return places[id] ?? rest.firstIndex(of: id).flatMap { free.indices.contains($0) ? free[$0] : nil }
    }
    static func strength(_ id: String, among services: [String]) -> Double { place(id, among: services).map { strengths[$0] } ?? 0.14 }
    static func color(_ id: String, among services: [String], _ scheme: ColorScheme) -> Color {
        guard let place = place(id, among: services) else { return .secondary.opacity(0.55) }
        let hex = (scheme == .dark ? dark : light)[place]
        return Color(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
