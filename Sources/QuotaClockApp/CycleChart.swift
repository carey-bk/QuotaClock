import SwiftUI
import QuotaCore

/// Where everything in the chart stands. The drawing, the rows and the floating card all go by it, so that none has to ask the layout.
struct CycleGeometry: Equatable {
    struct Row: Identifiable, Equatable {
        let id: String, y: CGFloat, height: CGFloat
        /// Nil for the heading of a service with several accounts.
        let lane: CycleLane?
        let group: SourceGroup
        var isGrouped: Bool { group.sources.count > 1 }
    }
    static let row: CGFloat = 38, extra: CGFloat = 32, heading: CGFloat = 23, gap: CGFloat = 10, bar: CGFloat = 25
    static let reach: TimeInterval = 7 * 86_400

    let rows: [Row]
    let width: CGFloat, height: CGFloat, now: Date
    let names: CGFloat, actions: CGFloat
    static let ring: CGFloat = 46
    /// Balances alone need neither headings nor a time axis.
    let hasRings: Bool, hasAxis: Bool, axis: CGFloat

    init(_ groups: [SourceGroup], lanes: [String: [CycleLane]], width: CGFloat, actions: CGFloat, now: Date) {
        hasRings = lanes.values.contains { $0.contains { $0.fiveHour != nil } }; hasAxis = lanes.values.contains { $0.contains { $0.window != nil } }
        axis = hasRings || hasAxis ? 24 : 2
        var rows: [Row] = [], y = axis
        for (index, group) in groups.enumerated() {
            if index > 0 { y += Self.gap }
            if group.sources.count > 1 { rows.append(Row(id: group.id, y: y, height: Self.heading, lane: nil, group: group)); y += Self.heading }
            for lane in group.sources.flatMap({ lanes[$0.id] ?? [] }) {
                // A name on one line with neither ring nor time axis needs less room.
                let low = lane.window == nil && lane.fiveHour == nil && lane.source.accountLabel == nil, height = lane.leads && !low ? Self.row : Self.extra
                rows.append(Row(id: lane.id, y: y, height: height, lane: lane, group: group)); y += height
            }
        }
        self.rows = rows; self.width = width; height = y; self.now = now; self.actions = actions
        names = min(230, max(146, width * 0.25))
    }
    var ringCenter: CGFloat { names + Self.ring / 2 }
    var start: CGFloat { names + Self.ring + 6 }
    var end: CGFloat { max(start + 60, width - actions) }
    var first: Date { now.addingTimeInterval(-Self.reach) }
    var last: Date { now.addingTimeInterval(Self.reach) }
    var pointsPerSecond: Double { (end - start) / (2 * Self.reach) }
    func x(_ date: Date) -> CGFloat { start + date.timeIntervalSince(first) * pointsPerSecond }
    func date(_ x: CGFloat) -> Date { first.addingTimeInterval((x - start) / pointsPerSecond) }
    func bar(_ row: Row) -> CGRect { CGRect(x: start, y: row.y + (row.height - Self.bar) / 2, width: end - start, height: Self.bar) }
    static func y(_ remaining: Double, in bar: CGRect) -> CGFloat { bar.maxY - bar.height * remaining / 100 }
    /// Marks of resets on the axis, so far apart that they can be told from each other.
    func marks(_ lane: CycleLane) -> [(at: Date, count: Int)] {
        guard lane.leads else { return [] }
        return (lane.source.resets?.marks(within: 16 / pointsPerSecond) ?? []).filter { $0.at > now && $0.at < last }
    }
}

/// What the pointer rests on. Kept apart from the chart, so that moving the pointer redraws nothing but the floating card.
@MainActor @Observable final class CycleHover {
    enum Target: Equatable { case turn(QuotaCycle, CycleUsage?), idle, fiveHour, resets }
    private(set) var row: CycleGeometry.Row?
    private(set) var target: Target?
    private(set) var x: CGFloat = 0
    func show(_ target: Target, in row: CycleGeometry.Row, x: CGFloat) {
        if self.row != row { self.row = row }
        if self.target != target { self.target = target }
        if self.x != x { self.x = x }
    }
    func clear(_ row: CycleGeometry.Row) { if self.row?.id == row.id { self.row = nil; target = nil } }
    /// Finds out what lies under the pointer on the time axis: a mark of a reset, a turn, or the room of an untouched quota.
    func rest(at x: CGFloat, in row: CycleGeometry.Row, _ geometry: CycleGeometry, usage: (QuotaCycle, CycleLane) -> CycleUsage?) {
        guard let lane = row.lane else { return }
        let date = geometry.date(x)
        if geometry.marks(lane).contains(where: { abs(geometry.x($0.at) - x) <= 9 }) { show(.resets, in: row, x: x) }
        else if let turn = lane.turns.last(where: { $0.start <= date && $0.end >= date }) {
            // What a turn took is added up once, not with every move of the pointer.
            if case .turn(let shown, let known) = target, self.row?.id == row.id, shown == turn { show(.turn(turn, known), in: row, x: x) }
            else { show(.turn(turn, usage(turn, lane)), in: row, x: x) }
        } else if lane.window?.notStarted == true, date > geometry.now { show(.idle, in: row, x: x) }
        else { clear(row) }
    }
}

/// Every source with what is left of its quotas, and the turns of the long ones side by side: the past week, what is left now, and how far it lasts.
struct CyclesCard: View {
    @ObservedObject var model: SnapshotController
    let sources: [SourcePresentation]
    /// Source → window → its turns, oldest first. Nil until they have been read.
    let turns: [String: [String: [QuotaCycle]]]?
    let now: Date
    let width: CGFloat
    let text: WindowText
    @State private var hover = CycleHover()
    /// The account to switch to, kept while the dialog closes so that its title does not change.
    @State private var requested: ProviderAccount?
    @State private var confirming = false
    @State private var revealed = Self.wasRevealed
    private static var wasRevealed = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let padding: CGFloat = 14
    #if ONBOARDING_PREVIEW
    /// Lets the pointer rest somewhere in pictures: a row, and hours from now. Without hours it is the ring or the ticket.
    static let rest = Notification.Name("QuotaClock.preview.rest")
    #endif

    var body: some View {
        let groups = SourceGroup.grouping(sources), connected = groups.map(\.id)
        let lanes = Dictionary(uniqueKeysWithValues: sources.map { source in (source.id, model.enabled(source.id) ? CycleLane.lanes(of: source, turns: turns?[source.id] ?? [:]) : [.paused(source)]) })
        // Room for "Switch" only where some account can be switched at all.
        let geometry = CycleGeometry(groups, lanes: lanes, width: width - 2 * Self.padding, actions: model.accounts.isEmpty ? 4 : 60, now: now)
        // One colour an AI helps to tell several apart. A chart of one has nothing to tell.
        let drawn = groups.filter { group in group.sources.contains { lanes[$0.id]?.contains { !$0.turns.isEmpty } == true } }.map(\.id)
        let colors = Dictionary(uniqueKeysWithValues: connected.map { ($0, drawn.count > 1 ? ServiceInk.color($0, among: connected, scheme) : ServiceInk.alone) })
        OverviewCard(padding: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    CardTitle(title: text("Quotas and cycles"))
                    InfoButton(text: text("Each bar is one cycle of a quota, and its height is what was left. The dashed line goes on at the current pace, the dashed frame is the next cycle. Costs are estimated from the logs on this Mac with public API rates."))
                }.padding(.horizontal, Self.padding).padding(.top, 13)
                ZStack(alignment: .topLeading) {
                    CycleDrawing(geometry: geometry, colors: colors, scheme: scheme, text: text, progress: revealed ? 1 : 0).equatable()
                    if geometry.hasRings {
                        Text(text("5H")).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                            .frame(width: CycleGeometry.ring + 12, height: 14).offset(x: geometry.ringCenter - CycleGeometry.ring / 2 - 6, y: 2).accessibilityHidden(true)
                    }
                    ForEach(geometry.rows) { row in
                        CycleRow(model: model, row: row, geometry: geometry, hover: hover, text: text, usage: { usage(of: $0, in: $1) }, switchTo: { requested = $0; confirming = true })
                            .frame(width: geometry.width, height: row.height).offset(y: row.y)
                    }
                    CycleHoverLayer(hover: hover, geometry: geometry, colors: colors, text: text, cause: { model.cause(of: $0, in: $1, among: sources, turns: turns ?? [:]) })
                }
                .frame(width: geometry.width, height: geometry.height, alignment: .topLeading).padding(.horizontal, Self.padding)
            }.padding(.bottom, 9)
        }
        // The turns unfold once, the first time anyone sees them.
        .onChange(of: turns == nil, initial: true) { _, waiting in
            guard !waiting, !revealed else { return }
            Self.wasRevealed = true
            if reduceMotion { revealed = true } else { withAnimation(.easeOut(duration: 0.7)) { revealed = true } }
        }
        #if ONBOARDING_PREVIEW
        .onReceive(NotificationCenter.default.publisher(for: Self.rest)) { note in
            guard let place = note.object as? [String], let index = place.first.flatMap({ Int($0) }), geometry.rows.indices.contains(index) else { return }
            if let hours = Double(place[1]) { hover.rest(at: geometry.x(now.addingTimeInterval(hours * 3_600)), in: geometry.rows[index], geometry, usage: usage) }
            else { hover.show(place[1] == "ticket" ? .resets : .fiveHour, in: geometry.rows[index], x: place[1] == "ticket" ? geometry.names - 12 : geometry.ringCenter) }
        }
        #endif
        .confirmationDialog(text("Switch to %@?", requested?.signature ?? ""), isPresented: $confirming) {
            if let requested {
                Button(text("Switch")) {
                    // The account may have lost its login since the button was drawn; its page then goes on with signing in.
                    if !requested.switchOption(currentIdentity: model.currentIdentity(of: requested)).canSwitch { AppNavigator.shared.destination = .source(requested.sourceID) }
                    model.switchCodexAccount(requested)
                }
            }
            Button(text("Cancel"), role: .cancel) { }
        } message: { Text(text("This restarts Codex and interrupts running tasks.")) }
    }
    private func usage(of turn: QuotaCycle, in lane: CycleLane) -> CycleUsage? { model.usage(of: turn, in: lane, among: sources, turns: turns ?? [:], now: now) }
}

// MARK: Drawing

/// Days, turns, pace and the line of now, drawn by hand: one view however many turns there are, and none of the memory that Swift Charts takes.
/// Drawn again only when what it shows changes. Plain shapes, not a Canvas: see `Sketch`.
private struct CycleDrawing: View, Animatable, Equatable {
    let geometry: CycleGeometry
    let colors: [String: Color]
    let scheme: ColorScheme
    let text: WindowText
    /// How far the turns have unfolded, from left to right.
    var progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }
    private static let dash = StrokeStyle(lineWidth: 1, dash: [3, 3])

    var body: some View { SketchView(sketch: sketch).frame(width: geometry.width, height: geometry.height).accessibilityHidden(true) }
    private var sketch: Sketch {
        let sketch = Sketch(size: CGSize(width: geometry.width, height: geometry.height))
        guard geometry.hasAxis else { return sketch }
        days(sketch.pen)
        for row in geometry.rows {
            guard let lane = row.lane else { continue }
            draw(lane, in: geometry.bar(row), color: colors[row.group.id] ?? ServiceInk.alone, sketch.pen)
        }
        if let last = geometry.rows.last(where: { $0.lane?.window != nil }) {
            sketch.pen.stroke(line(geometry.x(geometry.now), geometry.axis - 6, last.y + last.height), .primary.opacity(0.85), lineWidth: 1.25)
        }
        return sketch
    }
    /// A line through every row with a time axis. A balance has none and is not crossed out.
    private func stroke(_ x: CGFloat, from top: CGFloat, color: Color, width: CGFloat, _ pen: Sketch.Pen) {
        var from = top, path = Path()
        for row in geometry.rows {
            if let lane = row.lane, lane.window == nil { from = row.y + row.height; continue }
            path.addPath(line(x, from, row.y + row.height)); from = row.y + row.height
        }
        pen.stroke(path, color, lineWidth: width)
    }
    private func line(_ x: CGFloat, _ from: CGFloat, _ to: CGFloat) -> Path { Path { $0.move(to: CGPoint(x: x, y: from)); $0.addLine(to: CGPoint(x: x, y: to)) } }

    private func days(_ pen: Sketch.Pen) {
        let calendar = Calendar.current, today = calendar.startOfDay(for: geometry.now), now = geometry.x(geometry.now)
        let label = text("Now"), size = Sketch.size(of: label, .systemFont(ofSize: 10.5, weight: .medium)), taken = (now - size.width / 2 - 5)...(now + size.width / 2 + 5)
        pen.draw(Text(label).font(.system(size: 10.5, weight: .medium)).foregroundStyle(.primary), at: CGPoint(x: now, y: 9))
        let perDay = geometry.pointsPerSecond * 86_400, every = perDay >= 40 ? 1 : perDay >= 20 ? 2 : 3
        for offset in -7...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today), day > geometry.first, day < geometry.last else { continue }
            let x = geometry.x(day)
            stroke(x, from: geometry.axis - 4, color: .primary.opacity(0.08), width: 1, pen)
            guard offset % every == 0 else { continue }
            let name = text.date(day, "MM/dd"), width = Sketch.size(of: name, .monospacedDigitSystemFont(ofSize: 10, weight: .regular)).width
            guard !taken.overlaps((x + 3)...(x + 3 + width)), x + 3 + width <= geometry.end + 4 else { continue }
            pen.draw(Text(name).font(.system(size: 10)).monospacedDigit().foregroundStyle(.secondary), at: CGPoint(x: x + 3, y: 9), anchor: .leading)
        }
    }

    private func frame(from: Date, to: Date, in bar: CGRect) -> Path {
        let left = max(bar.minX, geometry.x(from)), right = min(bar.maxX, geometry.x(to) - 2)
        // Square where the turn goes on beyond the chart.
        let opens = geometry.x(from) < bar.minX - 1 ? 0.0 : 5, closes = geometry.x(to) > bar.maxX + 1 ? 0.0 : 5
        return Path(roundedRect: CGRect(x: left, y: bar.minY, width: max(2, right - left), height: bar.height),
                    cornerRadii: RectangleCornerRadii(topLeading: opens, bottomLeading: opens, bottomTrailing: closes, topTrailing: closes))
    }
    private func draw(_ lane: CycleLane, in bar: CGRect, color: Color, _ pen: Sketch.Pen) {
        let now = geometry.now, whole = pen
        var pen = pen
        if progress < 1 { pen.clip(to: Path(CGRect(x: bar.minX, y: bar.minY - 5, width: bar.width * progress, height: bar.height + 10))) }
        for turn in lane.turns where turn.end > geometry.first && turn.start < geometry.last {
            let frame = frame(from: turn.start, to: turn.end, in: bar)
            pen.fill(frame, color.opacity(0.14)); pen.stroke(frame, color.opacity(0.28), lineWidth: 0.75)
            var inner = pen; inner.clip(to: frame)
            guard let first = turn.points.first, let last = turn.points.last else { continue }
            func place(_ point: QuotaCycle.Point) -> CGPoint { CGPoint(x: geometry.x(point.at), y: CycleGeometry.y(point.remaining, in: bar)) }
            // Nothing was recorded before the first reading, only that it began full.
            if turn.beginsFull, first.at.timeIntervalSince(turn.start) > 3_600 {
                let way = Path { $0.move(to: CGPoint(x: geometry.x(turn.start), y: bar.minY)); $0.addLine(to: place(first)) }
                inner.stroke(way, color.opacity(0.6), style: Self.dash)
            }
            let left = Path { path in
                path.move(to: CGPoint(x: place(first).x, y: bar.maxY)); turn.points.forEach { path.addLine(to: place($0)) }
                path.addLine(to: CGPoint(x: place(last).x, y: bar.maxY)); path.closeSubpath()
            }
            inner.fill(left, color.opacity(turn.isRunning ? 0.88 : 0.5))
        }
        guard let window = lane.window else { return }
        var ahead = pen, pacing = pen
        let figure = QuotaFormat.percentage(window.remaining)
        // Right at the line of now, so that nobody takes it for a forecast.
        let size = Sketch.size(of: figure, Sketch.serif(15)), place = CGRect(x: geometry.x(now) + 7, y: bar.midY - size.height / 2, width: size.width, height: size.height)
        // The lines ahead leave room for the figure instead of running through it.
        ahead.clip(to: Path(place.insetBy(dx: -4, dy: -1)), inverse: true)
        pacing.clip(to: Path(CGRect(x: place.maxX + 5, y: bar.minY - 4, width: max(0, bar.maxX - place.maxX), height: bar.height + 8)))
        if let reset = window.resetAt, let duration = window.duration, duration > 18_000 {
            if window.notStarted { ahead.stroke(self.frame(from: now, to: now.addingTimeInterval(duration), in: bar), color.opacity(0.55), style: Self.dash) }
            else if reset > now {
                if reset < geometry.last.addingTimeInterval(-3 * 3_600) { ahead.stroke(self.frame(from: reset, to: reset.addingTimeInterval(duration), in: bar), color.opacity(0.55), style: Self.dash) }
                if let pace = window.pace {
                    let end = end(of: window, pace, until: reset, duration: duration), from = CGPoint(x: geometry.x(now), y: CycleGeometry.y(window.remaining, in: bar))
                    pacing.stroke(Path { $0.move(to: from); $0.addLine(to: CGPoint(x: geometry.x(end.at), y: CycleGeometry.y(end.left, in: bar))) }, color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    if end.left <= 0 { pacing.fill(Path(ellipseIn: CGRect(x: geometry.x(end.at) - 2.5, y: bar.maxY - 2.5, width: 5, height: 5)), color) }
                }
            }
        }
        for mark in geometry.marks(lane) {
            let x = geometry.x(mark.at)
            ahead.stroke(line(x, bar.minY + 6, bar.maxY), .primary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            let ticket = CGRect(x: x - 8, y: bar.minY - 4, width: 16, height: 10)
            pen.fill(TicketShape().path(in: ticket), .primary.opacity(0.72))
            if mark.count > 1 { pen.draw(Text("\(mark.count)").font(.system(size: 8, weight: .semibold)).foregroundStyle(scheme == .dark ? Color.black : .white), at: CGPoint(x: ticket.midX, y: ticket.midY)) }
        }
        var shown = whole; shown.opacity = lane.source.isStale ? 0.5 : 1
        shown.draw(Text(figure).font(.system(size: 15, design: .serif)).monospacedDigit().foregroundStyle(window.tone.color(scheme) ?? .primary), at: CGPoint(x: place.midX, y: place.midY))
    }
    /// Where the average pace since the turn began leads to: an empty quota, or what is left at the reset.
    private func end(of window: QuotaWindowPresentation, _ pace: QuotaPace, until reset: Date, duration: TimeInterval) -> (at: Date, left: Double) {
        if case .runsOut(let date) = pace { return (date, 0) }
        let ahead = reset.timeIntervalSince(geometry.now), elapsed = duration - ahead
        return (reset, max(0.01, window.remaining - (elapsed > 0 ? (100 - window.remaining) / elapsed * ahead : 0)))
    }
}

// MARK: Rows

/// The name, the ring and the action beside the drawing, and what the pointer finds on it.
private struct CycleRow: View {
    @ObservedObject var model: SnapshotController
    let row: CycleGeometry.Row
    let geometry: CycleGeometry
    let hover: CycleHover
    let text: WindowText
    let usage: (QuotaCycle, CycleLane) -> CycleUsage?
    let switchTo: (ProviderAccount) -> Void
    @State private var hovered = false

    var body: some View {
        if let lane = row.lane { self.lane(lane) } else {
            HStack(spacing: 8) { ServiceMark(familyID: row.group.id).frame(width: 16); Text(row.group.title).font(.system(size: 13.5, design: .serif)) }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        }
    }
    private func open(_ lane: CycleLane) { AppNavigator.shared.destination = .source(lane.source.id) }
    private func account(_ lane: CycleLane) -> ProviderAccount? { model.accounts.first { $0.sourceID == lane.source.id } }

    private func lane(_ lane: CycleLane) -> some View {
        HStack(spacing: 0) {
            name(lane).frame(width: geometry.names, alignment: .leading)
            Group {
                if let window = lane.fiveHour {
                    QuotaRing(remaining: window.remaining).opacity(lane.source.isStale ? 0.5 : 1).contentShape(Rectangle())
                        .onHover { $0 ? hover.show(.fiveHour, in: row, x: geometry.ringCenter) : hover.clear(row) }
                }
            }.frame(width: CycleGeometry.ring)
            timeline(lane).frame(width: geometry.end - geometry.names - CycleGeometry.ring, height: row.height)
            Spacer(minLength: 0)
            if lane.leads { action(lane) }
        }
        .frame(maxHeight: .infinity)
        .background { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(hovered ? 0.04 : 0)).padding(.horizontal, -8) }
        .contentShape(Rectangle()).onTapGesture { open(lane) }
        .onHover { hovered = $0; if !$0 { hover.clear(row) } }
        .contextMenu {
            if let account = switchable(lane) { Button(text("Switch") + "…") { begin(account, lane) } }
            Button(text("Refresh")) { model.refresh(lane.source.id) }.disabled(model.refreshing || !model.enabled(lane.source.id) || lane.source.isRememberedLogin)
            if lane.source.isRememberedLogin { Divider(); Button(text("Forget This Account")) { model.forgetLogin(lane.source.id) } }
        }
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityLabel(spoken(lane)).accessibilityAction { open(lane) }
        .accessibilityActions { if let account = switchable(lane) { Button(text("Switch")) { begin(account, lane) } } }
    }
    @ViewBuilder private func name(_ lane: CycleLane) -> some View {
        if lane.leads {
            HStack(spacing: 8) {
                SourceLeading(source: lane.source, grouped: row.isGrouped)
                SourceTitle(source: lane.source, label: lane.source.accountLabel ?? lane.source.rowFamily ?? lane.name.flatMap { model.enabled(lane.source.id) ? text($0) : nil }, size: 13.5, grouped: row.isGrouped)
                Spacer(minLength: 2)
                if let resets = lane.source.resets, model.enabled(lane.source.id) {
                    ResetTicket(count: resets.count).padding(.vertical, 8).contentShape(Rectangle())
                        .onHover { $0 ? hover.show(.resets, in: row, x: geometry.names - 12) : hover.clear(row) }
                }
            }
        } else {
            Text(text(lane.name ?? "")).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8).padding(.leading, 24)
        }
    }
    @ViewBuilder private func timeline(_ lane: CycleLane) -> some View {
        if !model.enabled(lane.source.id) { note(text("Paused")) }
        else if lane.window != nil {
            Color.clear.contentShape(Rectangle()).onContinuousHover { phase in
                guard case .active(let point) = phase else { hover.clear(row); return }
                hover.rest(at: point.x + geometry.names + CycleGeometry.ring, in: row, geometry, usage: usage)
            }
        } else if let headline = lane.source.headline, lane.fiveHour == nil {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(headline).font(.system(size: 15, design: .serif)).monospacedDigit()
                Text(text(lane.source.headlineLabel)).font(.system(size: 10.5)).foregroundStyle(.secondary)
            }.opacity(lane.source.isStale ? 0.5 : 1).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 6)
        } else if lane.fiveHour == nil { note(text("No data yet")) } else { Color.clear }
    }
    private func note(_ value: String) -> some View { Text(value).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 6) }

    /// Another saved account of the same service that could become the signed-in one.
    private func switchable(_ lane: CycleLane) -> ProviderAccount? {
        guard lane.leads, lane.source.isCurrentLogin != true, model.switchingAccountID == nil, !model.signingIn else { return nil }
        if case .signInRequired = lane.source.status { return nil }
        return account(lane)
    }
    private func begin(_ account: ProviderAccount, _ lane: CycleLane) {
        if account.switchOption(currentIdentity: model.currentIdentity(of: account)).canSwitch { switchTo(account) } else { open(lane); model.switchCodexAccount(account) }
    }
    /// Signing in again, switching to another saved account, or nothing. No service is named here.
    @ViewBuilder private func action(_ lane: CycleLane) -> some View {
        if let account = account(lane), model.switchingAccountID == account.id { ProgressView().controlSize(.mini) }
        else if case .signInRequired = lane.source.status { quiet(text("Sign In")) { open(lane) } }
        else if row.isGrouped, lane.source.isCurrentLogin == true { Text(text("Current")).font(.system(size: 11)).foregroundStyle(.secondary) }
        else if lane.source.isRememberedLogin { Text(text("Not signed in")).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8) }
        else if let account = switchable(lane), hovered { quiet(text("Switch")) { begin(account, lane) } }
        else if let logins = lane.source.logins {
            // One below the other, as the column is narrow.
            Text(logins.replacingOccurrences(of: " · ", with: "\n")).font(.system(size: 10)).foregroundStyle(.secondary).multilineTextAlignment(.trailing).lineLimit(2).minimumScaleFactor(0.7)
                .help(text("Signed in with this account: %@", logins))
        }
    }
    private func quiet(_ title: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 7).padding(.vertical, 3)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private func spoken(_ lane: CycleLane) -> String {
        func window(_ window: QuotaWindowPresentation?) -> String? {
            guard let window else { return nil }
            let state = window.notStarted ? text("Not started") : window.resetAt.map { text("Resets in %@", QuotaFormat.countdown(to: $0, now: geometry.now)) }
            return [text.window(window, of: lane.source) + " " + QuotaFormat.percentage(window.remaining), state].compactMap { $0 }.joined(separator: ", ")
        }
        let windows = [window(lane.fiveHour), window(lane.window)].compactMap { $0 }
        return [[lane.source.title, lane.source.nickname, lane.leads ? lane.source.plan : lane.name.map { text($0) }].compactMap { $0 }.joined(separator: " "),
                row.isGrouped && lane.source.isCurrentLogin == true ? text("Current") : lane.source.isRememberedLogin ? text("Not signed in") : nil, model.enabled(lane.source.id) ? nil : text("Paused")].compactMap { $0 }
            .appending(windows.isEmpty ? [lane.source.headline].compactMap { $0 } : windows)
            .appending(lane.leads ? [lane.source.resets.map { ResetList.spoken($0, now: geometry.now, text: text) }].compactMap { $0 } : []).joined(separator: "; ")
    }
}
private extension Array { func appending(_ other: [Element]) -> [Element] { self + other } }

// MARK: Floating card

/// The only part that follows the pointer: a line through the turn, and a card with its figures.
private struct CycleHoverLayer: View {
    let hover: CycleHover
    let geometry: CycleGeometry
    let colors: [String: Color]
    let text: WindowText
    let cause: (QuotaCycle, CycleLane) -> QuotaCycle.Cause?
    @Environment(\.colorScheme) private var scheme
    private static let width: CGFloat = 244
    var body: some View {
        ZStack(alignment: .topLeading) {
            if let target = hover.target, let row = geometry.rows.first(where: { $0.id == hover.row?.id }), let lane = row.lane {
                if case .turn(let turn, _) = target { pointer(turn, in: geometry.bar(row), color: colors[row.group.id] ?? ServiceInk.alone) }
                let below = row.y + row.height / 2 < geometry.height * 0.55 || row.y < 190, left = min(max(-6, hover.x - Self.width / 2), geometry.width - Self.width + 6)
                card(target, lane).frame(width: Self.width)
                    .frame(height: below ? nil : max(0, row.y - 4), alignment: .bottom)
                    .offset(x: left, y: below ? row.y + row.height + 2 : 0)
                    .fixedSize(horizontal: false, vertical: below)
            }
        }.frame(width: geometry.width, height: geometry.height, alignment: .topLeading).allowsHitTesting(false).accessibilityHidden(true)
    }
    private func pointer(_ turn: QuotaCycle, in bar: CGRect, color: Color) -> some View {
        let left = max(bar.minX, geometry.x(turn.start)), right = min(bar.maxX, geometry.x(turn.end) - 2)
        let date = min(geometry.date(hover.x), geometry.now), value = turn.remaining(at: date)
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 5).strokeBorder(color, lineWidth: 1.5).frame(width: max(2, right - left), height: bar.height).offset(x: left, y: bar.minY)
            Rectangle().fill(Color.primary.opacity(0.7)).frame(width: 1, height: bar.height).offset(x: hover.x, y: bar.minY)
            if let value, geometry.date(hover.x) <= geometry.now {
                Circle().fill(Color.primary).frame(width: 5, height: 5).offset(x: hover.x - 2, y: CycleGeometry.y(value, in: bar) - 2.5)
            }
        }
    }
    private func card(_ target: CycleHover.Target, _ lane: CycleLane) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if case .resets = target, let resets = lane.source.resets {
                ResetList(resets: resets, now: geometry.now, text: text)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    SourceTitle(source: lane.source, size: 14)
                    Spacer(minLength: 0)
                    Text(heading(target, lane)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                }
                switch target {
                case .turn(let turn, let usage): figures(of: turn, usage, lane)
                case .idle: note(text("Not started")); note(text("A cycle begins with the first use."))
                case .fiveHour:
                    if let window = lane.fiveHour {
                        line(text("Remaining"), QuotaFormat.percentage(window.remaining))
                        if window.notStarted { note(text("Not started")) }
                        else if let reset = window.resetAt { line(text("Until reset"), QuotaFormat.countdown(to: reset, now: geometry.now) + " · " + text.clock(reset)) }
                    }
                case .resets: EmptyView()
                }
            }
        }
        .floatingCard(scheme)
    }
    private func heading(_ target: CycleHover.Target, _ lane: CycleLane) -> String {
        let state = switch target {
        case .turn(let turn, _): text(turn.isRunning ? "This cycle" : "Ended")
        case .fiveHour: text("5-hour quota")
        case .idle, .resets: ""
        }
        return [lane.leads ? lane.source.plan : lane.name.map { text($0) }, state].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
    @ViewBuilder private func figures(of turn: QuotaCycle, _ usage: CycleUsage?, _ lane: CycleLane) -> some View {
        Text(text.date(turn.start, "MM/dd HH:mm") + " – " + text.date(turn.end, "MM/dd HH:mm")).font(.system(size: 10.5)).monospacedDigit().foregroundStyle(.secondary).padding(.bottom, 1)
        line(text(turn.isRunning ? "Remaining" : "Left at the end"), QuotaFormat.percentage(turn.remaining))
        if lane.leads, TokenLogs.engineIDs[DisplaySourceID.provider(of: lane.source.familyID)] != nil {
            if let local = usage?.local, local.isAmbiguous { note(text("Multiple accounts share this reset time.")) }
            else if let local = usage?.local {
                line(text("API equivalent"), text.cost(local.cost, approx: local.cost.usd > 0))
                line(text("Tokens on this Mac"), (local.isEstimated ? "≈ " : "") + text.tokens(local.tokens))
            } else { line(text("Tokens on this Mac"), text("No records"), quiet: true) }
            if let other = usage?.other { line(text("Other devices"), (usage?.otherIsEstimated == true ? "≈ " : "") + text.tokens(other)) }
        }
        let date = geometry.date(hover.x)
        if date < geometry.now.addingTimeInterval(-3_600), let value = turn.remaining(at: date) { line(text("Left at %@", text.date(date, "MM/dd HH:mm")), QuotaFormat.percentage(value)) }
        ForEach(text.notes(on: turn, cause(turn, lane), service: lane.source.title), id: \.self) { note($0) }
        if turn.isRunning, case .runsOut(let end) = lane.window?.pace, end > geometry.now { note(text("At this pace, the limit runs out around %@.", text.clock(end))) }
        if turn.isRunning, lane.source.isStale, let read = lane.source.updatedAt { note(text("Updated %@", text.ago(read, now: geometry.now))) }
    }
    private func line(_ title: String, _ value: String, quiet: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(value).font(.system(size: 12.5, design: .serif)).monospacedDigit().foregroundStyle(quiet ? .secondary : .primary)
        }.lineLimit(1).minimumScaleFactor(0.8)
    }
    private func note(_ value: String) -> some View { Text(value).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
}
