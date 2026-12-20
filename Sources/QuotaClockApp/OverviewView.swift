import SwiftUI
import QuotaCore

/// What was used and what is left, told without judging: today, every quota with its cycles, the week and its models,
/// and the habits of up to a year.
struct OverviewView: View {
    @ObservedObject var model: SnapshotController
    let sources: [SourcePresentation]
    let now: Date
    /// Tokens or cost, as chosen at the top of the window.
    let unit: UsageUnit
    /// Source → window → its turns, from the recorded histories.
    @State private var turns: [String: [String: [QuotaCycle]]]?
    private static let gap: CGFloat = 12
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private struct Reading: Equatable { let revision: UUID?, sources: [String], time: Int }

    var body: some View {
        if sources.isEmpty { empty } else {
            GeometryReader { area in
                let width = max(320, area.size.width - 44)
                ScrollView {
                    VStack(alignment: .leading, spacing: Self.gap) {
                        if let error = model.error { failure(error) }
                        if hasTokens { TodayCard(facts: facts, connected: services.map(\.id), unit: unit, width: width, text: t) }
                        // Its floating card reaches over the ones below.
                        CyclesCard(model: model, sources: sources, turns: turns, now: now, width: width, text: t).zIndex(1)
                        if hasTokens { week(width); ActivityCard(activity: model.activity, services: services.map(\.id), unit: unit, width: width, now: now, text: t) }
                    }.padding(.horizontal, 22).padding(.vertical, 16)
                }
            }
            // Counts the logs again while the page can be seen. The model skips what was read a moment ago.
            .task(id: Int(now.timeIntervalSinceReferenceDate / 60)) {
                if SnapshotController.showsMainWindow { model.readTokenLogs(olderThan: 600) }
            }
            // Turns are put together when there are new figures and someone can see them, and now and then while nothing arrives.
            .task(id: SnapshotController.showsMainWindow ? Reading(revision: model.snapshot?.revision, sources: sources.map(\.id), time: Int(now.timeIntervalSinceReferenceDate / 600)) : nil) {
                guard SnapshotController.showsMainWindow else { return }
                let next = await model.turns(of: sources, now: now)
                if !Task.isCancelled, next != turns { turns = next }
            }
        }
    }

    private var services: [(id: String, title: String)] { SourceGroup.grouping(sources).map { ($0.id, $0.title) } }
    private var hasTokens: Bool { model.activity.firstDay(of: services.map(\.id)) != nil }

    private var facts: TodayFacts {
        let ids = services.map(\.id), midnight = Calendar.current.startOfDay(for: now), models = model.activity.models(last: 1, of: ids, now: now)
        var facts = TodayFacts(days: model.activity.totals(last: 14, of: ids, now: now), services: model.activity.services(last: 1, of: services, now: now))
        facts.services = ServiceTokens.folded(facts.services.ranked(by: unit) { $0.value($1) }, limit: 4, title: t("Other"))
        facts.model = models.ranked(by: unit) { $0.value($1) }.first
        facts.cacheShare = model.activity.cacheShare(of: ids, on: now)
        facts.month = ServiceTokens.sum(model.activity.totals(last: Calendar.current.component(.day, from: now), of: ids, now: now))
        facts.quotas = sources.compactMap { source in
            guard model.enabled(source.id), let window = source.pools.first?.weekly, let cycles = turns?[source.id]?[window.id] else { return nil }
            let used = QuotaCycle.used(cycles, since: midnight)
            return used >= 0.5 ? (source, used) : nil
        }.sorted { $0.used > $1.used }
        return facts
    }
    @ViewBuilder private func week(_ width: CGFloat) -> some View {
        let ids = services.map(\.id), week = model.activity.services(last: 7, of: services, now: now).ranked(by: unit) { $0.value($1) }
        let models = !model.activity.models(last: 30, of: ids, now: now).isEmpty
        HStack(alignment: .top, spacing: Self.gap) {
            if !week.isEmpty { WeekCard(services: ServiceTokens.folded(week, limit: 4, title: t("Other")), connected: ids, unit: unit, text: t) }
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
