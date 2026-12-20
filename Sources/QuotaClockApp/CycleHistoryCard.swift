import SwiftUI
import QuotaCore

/// The latest turns of a source's quota side by side, the running one last: how much of each was used, and what that took.
struct CycleHistoryCard: View {
    /// The quotas of the source with more than one turn to compare.
    let lanes: [CycleLane]
    let usage: (QuotaCycle, CycleLane) -> CycleUsage?
    let cause: (QuotaCycle, CycleLane) -> QuotaCycle.Cause?
    let width: CGFloat
    let text: WindowText
    @State private var chosen: String?
    private static let most = 8, column: CGFloat = 64, gap: CGFloat = 10, titles: CGFloat = 108, bar: CGFloat = 50

    private struct Turn: Identifiable { let cycle: QuotaCycle, usage: CycleUsage?; var id: Date { cycle.id } }

    var body: some View {
        if let lane = lanes.first(where: { $0.id == chosen }) ?? lanes.first {
            let room = Int((width - 28 - Self.titles) / (Self.column + Self.gap))
            let turns = lane.turns.suffix(min(Self.most, max(2, room))).map { Turn(cycle: $0, usage: usage($0, lane)) }
            OverviewCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 5) {
                        CardTitle(title: text("Cycle history"))
                        InfoButton(text: text("How much of the quota each cycle used, the running one last. Costs are estimated from the logs on this Mac with public API rates."))
                        Spacer(minLength: 8)
                        if lanes.count > 1 { ChoicePills(choices: lanes.map { ($0.id, name($0)) }, selection: Binding(get: { lane.id }, set: { chosen = $0 })) }
                    }
                    Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: Self.gap, verticalSpacing: 5) {
                        GridRow {
                            blank
                            ForEach(turns) { turn in
                                VStack(spacing: 1) { cell(dates(turn.cycle), size: 10, quiet: !turn.cycle.isRunning); cell(state(turn.cycle), size: 10, quiet: true) }.help(([span(turn.cycle)] + text.notes(on: turn.cycle, cause(turn.cycle, lane), service: lane.source.title)).joined(separator: "\n"))
                            }
                        }
                        GridRow { blank; ForEach(turns) { bar($0.cycle) } }
                        row("Used", turns, size: 17) { (QuotaFormat.percentage(100 - $0.cycle.remaining), nil) }
                        // A service without logs on this Mac has nothing to say here.
                        if turns.contains(where: { $0.usage != nil }) {
                            row("API equivalent", turns) { turn in
                                guard let local = turn.usage?.local else { return ("—", text("No records")) }
                                return local.isAmbiguous ? ("—", text("Multiple accounts share this reset time.")) : (text.cost(local.cost, compact: true), nil)
                            }
                            row("Tokens on this Mac", turns) { turn in
                                guard let local = turn.usage?.local, !local.isAmbiguous else { return ("—", nil) }
                                return ((local.isEstimated ? "≈ " : "") + text.tokens(local.tokens), nil)
                            }
                        }
                        if turns.contains(where: { $0.usage?.other != nil }) {
                            row("Other devices", turns) { turn in (turn.usage?.other.map { (turn.usage?.otherIsEstimated == true ? "≈ " : "") + text.tokens($0) } ?? "—", nil) }
                        }
                    }
                }
            }
        }
    }
    private var blank: some View { Color.clear.frame(width: 1, height: 1).gridColumnAlignment(.leading) }
    private func row(_ title: String, _ turns: [Turn], size: CGFloat = 12.5, _ value: @escaping (Turn) -> (figure: String, note: String?)) -> some View {
        GridRow {
            Text(text(title)).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize()
            ForEach(turns) { turn in
                let value = value(turn)
                cell(value.figure, size: size, quiet: value.figure == "—").help(value.note ?? "")
            }
        }
    }
    private func cell(_ value: String, size: CGFloat, quiet: Bool) -> some View {
        Text(value).font(.system(size: size, design: size > 11 ? .serif : .default)).monospacedDigit().foregroundStyle(quiet ? .secondary : .primary)
            .lineLimit(1).minimumScaleFactor(0.75).frame(minWidth: Self.column, maxWidth: .infinity, alignment: .leading)
    }
    /// Only the share that was used counts here, however long the turn lasted.
    private func bar(_ cycle: QuotaCycle) -> some View {
        let used = min(100, max(0, 100 - cycle.remaining))
        return ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.07))
            Rectangle().fill(Color.primary.opacity(cycle.isRunning ? 0.78 : 0.42)).frame(height: Self.bar * used / 100)
        }
        .frame(height: Self.bar).clipShape(RoundedRectangle(cornerRadius: 5)).frame(maxWidth: 76).frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
    }
    private func name(_ lane: CycleLane) -> String { text(lane.name ?? lane.source.rowFamily ?? "Weekly") }
    private func dates(_ cycle: QuotaCycle) -> String { text.date(cycle.start, "MM/dd") + " – " + text.date(cycle.end, "MM/dd") }
    private func span(_ cycle: QuotaCycle) -> String { text.date(cycle.start, "MM/dd HH:mm") + " – " + text.date(cycle.end, "MM/dd HH:mm") }
    private func state(_ cycle: QuotaCycle) -> String {
        switch cycle.ending {
        case .running: text("This cycle")
        case .early: text("Reset early")
        case .cut: text("Account changed")
        case .reset: " " // Keeps its line, so that all columns stay level.
        }
    }
}
