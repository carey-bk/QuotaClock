import SwiftUI
import QuotaCore

/// What the charts of the main window show, as chosen last. Kept in the user defaults, but not observed there: AppStorage draws a view again
/// whenever anything at all is written, and the system writes the place of the sidebar while it slides.
@MainActor @Observable final class DisplayChoices {
    static let shared = DisplayChoices()
    var unit: UsageUnit { didSet { Self.store.set(unit.rawValue, forKey: "overview.unit") } }
    var usageRange: UsageRange { didSet { Self.store.set(usageRange.rawValue, forKey: "overview.usageRange") } }
    var activityRange: ActivityRange { didSet { Self.store.set(activityRange.rawValue, forKey: "overview.activityRange") } }
    /// The days of the models on the overview.
    var modelDays: Int { didSet { Self.store.set(modelDays, forKey: "overview.modelDays") } }
    /// The range on the pages of the sources.
    var sourceRange: UsageRange { didSet { Self.store.set(sourceRange.rawValue, forKey: "source.usageRange") } }
    private static var store: UserDefaults { .standard }
    private init() {
        let store = Self.store
        unit = store.string(forKey: "overview.unit").flatMap(UsageUnit.init(rawValue:)) ?? .tokens
        usageRange = UsageRange(rawValue: store.integer(forKey: "overview.usageRange")) ?? .today
        activityRange = ActivityRange(rawValue: store.integer(forKey: "overview.activityRange")) ?? .half
        modelDays = UsageRange(rawValue: store.integer(forKey: "overview.modelDays"))?.rawValue ?? 7
        sourceRange = UsageRange(rawValue: store.integer(forKey: "source.usageRange")) ?? .week
    }
}
