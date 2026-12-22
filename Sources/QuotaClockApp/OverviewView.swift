import SwiftUI
import QuotaCore

/// What was used and what is left, told without judging: today or the last days, every quota with its cycles,
/// and the habits of up to a year beside the models.
struct OverviewView: View {
    @ObservedObject var model: SnapshotController
    let sources: [SourcePresentation]
    let now: Date
    /// Tokens or cost, as chosen at the top of the window.
    let unit: UsageUnit
    @Bindable private var choices = DisplayChoices.shared
    private var range: UsageRange { choices.usageRange }
    /// Source → window → its turns, from the recorded histories.
    @State private var turns: [String: [String: [QuotaCycle]]]?
    private static let gap: CGFloat = 12
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private struct Reading: Equatable { let revision: UUID?, sources: [String], time: Int }

    var body: some View {
        if sources.isEmpty { empty } else {
            SteadyPage { room in
                let width = max(320, room - 44)
                ScrollView {
                    VStack(alignment: .leading, spacing: Self.gap) {
                        if let error = model.error { failure(error) }
                        if hasTokens { UsageCard(facts: facts, range: $choices.usageRange, connected: services.map(\.id), unit: unit, width: width, text: t) }
                        // Its floating card reaches over the ones below.
                        CyclesCard(model: model, sources: sources, turns: turns, now: now, width: width, text: t).zIndex(1)
                        if hasTokens { habits(width) }
                    }.padding(.horizontal, 22).padding(.vertical, 16).background(ThinScrollers.Finest())
                }
            }
            // Counts the logs again while the page can be seen. The model skips what was read a moment ago.
            .task(id: Int(now.timeIntervalSinceReferenceDate / 60)) {
                if SnapshotController.showsMainWindow { model.readTokenLogs(olderThan: 600) }
            }
            // Turns are put together when there are new figures and someone can see them, and now and then while nothing arrives.
            // Until there are some it does not wait for that, so a page opened behind another window is not empty when it comes into view.
            .task(id: SnapshotController.showsMainWindow || !hasTurns ? Reading(revision: model.snapshot?.revision, sources: sources.map(\.id), time: Int(now.timeIntervalSinceReferenceDate / 600)) : nil) {
                guard SnapshotController.showsMainWindow || !hasTurns, model.coordinator != nil else { return }
                let next = await model.turns(of: sources, now: now)
                // While the app starts, its sources have no figures yet. That is not the same as having no turns.
                if turns == nil, next.values.allSatisfy(\.isEmpty), !sources.contains(where: { $0.updatedAt != nil }) { return }
                if !Task.isCancelled, next != turns { turns = next }
            }
        }
    }

    private var services: [(id: String, title: String)] { SourceGroup.grouping(sources).map { ($0.id, $0.title) } }
    private var hasTurns: Bool { turns?.values.contains { !$0.isEmpty } == true }
    private var hasTokens: Bool { model.activity.firstDay(of: services.map(\.id)) != nil }

    private var facts: UsageFacts {
        let ids = services.map(\.id), used = model.activity.services(last: range.rawValue, of: services, now: now).filter { $0.total > 0 }.ranked(by: unit) { $0.value($1) }
        var facts = UsageFacts(range: range, days: model.activity.totals(last: range.reach, of: ids, now: now), services: ServiceTokens.folded(used, limit: 4, title: t("Other")))
        facts.first = model.activity.firstDay(of: ids)
        facts.cacheShare = model.activity.cacheShare(of: ids, last: range.rawValue, now: now)
        guard range == .today else { return facts }
        facts.month = model.activity.month(of: ids, now: now)
        facts.model = model.activity.models(last: 1, of: ids, now: now).ranked(by: unit) { $0.value($1) }.first
        return facts
    }
    private func habits(_ width: CGFloat) -> some View {
        let ids = services.map(\.id), models = !model.activity.models(last: 30, of: ids, now: now).isEmpty, half = models ? ((width - Self.gap) / 2).rounded(.down) : width
        return HStack(alignment: .top, spacing: Self.gap) {
            ActivityCard(activity: model.activity, services: ids, unit: unit, width: half, now: now, text: t).frame(width: half)
            if models { ModelsCard(activity: model.activity, services: ids, connected: ids, now: now, unit: unit, text: t) }
        }.fixedSize(horizontal: false, vertical: true)
    }
    private func failure(_ error: String) -> some View {
        OverviewCard {
            HStack(alignment: .firstTextBaseline) {
                Label(t(error), systemImage: "exclamationmark.triangle").textSelection(.enabled)
                Spacer()
                Button(t("Done")) { model.error = nil }
            }.font(.system(size: 12))
        }
    }
    private var empty: some View {
        ContentUnavailableView {
            Label(t("No services yet"), systemImage: "gauge.with.needle")
        } description: { Text(t("Add a service to see its quota here, in the menu bar and in widgets.")) } actions: {
            Button(t("Add Service") + "…") { AppNavigator.shared.addService() }.buttonStyle(.borderedProminent)
        }
    }
}
