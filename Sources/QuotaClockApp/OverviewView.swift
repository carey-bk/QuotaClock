import SwiftUI
import QuotaCore

/// What was used and what is left, told without judging: tokens today and this week, the next resets,
/// every source's quota in one list, and the habits of the past year.
struct OverviewView: View {
    @ObservedObject var model: SnapshotController
    let sources: [SourcePresentation]
    let now: Date
    private static let gap: CGFloat = 12
    private var t: WindowText { WindowText(language: model.preferences.language) }

    var body: some View {
        if sources.isEmpty { empty } else {
            GeometryReader { area in
                let width = max(320, area.size.width - 44)
                ScrollView {
                    VStack(alignment: .leading, spacing: Self.gap) {
                        if let error = model.error { failure(error) }
                        summary(width)
                        QuotaListCard(model: model, sources: sources, now: now, width: width, text: t)
                        habits(width)
                    }.padding(.horizontal, 22).padding(.vertical, 16)
                }
            }
            // Counts the logs again while someone is looking. The model skips what was read a moment ago.
            .task(id: Int(now.timeIntervalSinceReferenceDate / 60)) {
                if NSApp.windows.contains(where: { $0.canBecomeMain && $0.occlusionState.contains(.visible) }) { model.readTokenLogs(olderThan: 240) }
            }
        }
    }

    private var services: [(id: String, title: String)] { SourceGroup.grouping(sources).map { ($0.id, $0.title) } }

    @ViewBuilder private func summary(_ width: CGFloat) -> some View {
        let week = model.activity.services(last: 7, of: services, now: now)
        let recent = model.activity.totals(last: 14, of: services.map(\.id), now: now)
        let resets = UpcomingReset.all(sources.filter { model.enabled($0.id) }, quotas: Dictionary(uniqueKeysWithValues: sources.map { ($0.id, model.quota($0.id)) }), now: now)
        if recent.contains(where: { $0.tokens > 0 }) {
            let today = TodayCard(days: recent, text: t), agents = WeekCard(services: ServiceTokens.folded(week, limit: 4, title: t("Other")), connected: services.map(\.id), text: t)
            if width >= 540 {
                HStack(alignment: .top, spacing: Self.gap) { today; agents; if !resets.isEmpty { ResetsCard(resets: resets, now: now, text: t) } }.fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(alignment: .top, spacing: Self.gap) { today; agents }.fixedSize(horizontal: false, vertical: true)
                if !resets.isEmpty { ResetsCard(resets: resets, now: now, text: t) }
            }
        } else if !resets.isEmpty { ResetsCard(resets: resets, now: now, text: t) }
    }
    @ViewBuilder private func habits(_ width: CGFloat) -> some View {
        let year = model.activity.totals(last: 365, of: services.map(\.id), now: now)
        if year.contains(where: { $0.tokens > 0 }) {
            let models = !model.activity.models(last: 30, of: services.map(\.id), now: now).isEmpty
            let side = models ? ((width - Self.gap) * 0.42).rounded() : 0
            HStack(alignment: .top, spacing: Self.gap) {
                ActivityCard(days: year, width: models ? width - Self.gap - side : width, text: t)
                if models { ModelsCard(activity: model.activity, services: services.map(\.id), connected: services.map(\.id), now: now, text: t).frame(width: side) }
            }.fixedSize(horizontal: false, vertical: true)
        }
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
