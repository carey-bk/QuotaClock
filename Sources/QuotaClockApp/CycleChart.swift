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
    /// A day is as wide in every window, so a wider one shows more of them, within reason.
    static let day: CGFloat = 39.5, fewest = 7.0, most = 28.0
    /// What is to come takes the larger part of the axis, up to two weeks.
    static let ahead = 0.6, farthest = 14.0
    /// The fewest and the most days that two fingers can bring on show.
    static let closest = 2.0, widest = 60.0

    let rows: [Row]
    let width: CGFloat, height: CGFloat, now: Date
    let names: CGFloat, actions: CGFloat
    static let ring: CGFloat = 46
    /// Balances alone need neither headings nor a time axis.
    let hasRings: Bool, hasAxis: Bool, axis: CGFloat
    /// The days on show while nothing was moved, and all there is to see by moving the axis.
    private(set) var first: Date, last: Date
    let earliest: Date, latest: Date
    /// How many days there are as long as nobody asks for more or fewer.
    private let usual: Double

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
        let start = names + Self.ring + 6
        usual = min(Self.most, max(Self.fewest, Double(max(60, width - actions - start) / Self.day)))
        (first, last) = Self.span(usual, around: now)
        let every = lanes.values.joined(), tickets = every.filter(\.leads).flatMap { $0.source.resets?.cards.compactMap(\.expiresAt) ?? [] }.filter { $0 < now.addingTimeInterval(35 * 86_400) }
        earliest = min(first, (every.flatMap(\.turns).map(\.start).min() ?? first).addingTimeInterval(-86_400 / 3))
        latest = max(last, now.addingTimeInterval(Self.farthest * 86_400), (tickets.max() ?? last).addingTimeInterval(86_400))
    }
    private static func span(_ days: Double, around now: Date) -> (Date, Date) {
        let next = min(farthest, days * ahead)
        return (now.addingTimeInterval((next - days) * 86_400), now.addingTimeInterval(next * 86_400))
    }
    /// The same rows with more or fewer days on the axis.
    func zoomed(_ scale: Double) -> CycleGeometry {
        guard scale != 1 else { return self }
        var copy = self
        (copy.first, copy.last) = Self.span(usual / limit(scale), around: now)
        return copy
    }
    /// Not closer than two days, and not wider than there is something to see.
    func limit(_ scale: Double) -> Double {
        let whole = min(Self.widest, latest.timeIntervalSince(earliest) / 86_400)
        return min(usual / Self.closest, max(usual / max(usual, whole), scale))
    }
    var ringCenter: CGFloat { names + Self.ring / 2 }
    var start: CGFloat { names + Self.ring + 6 }
    var end: CGFloat { max(start + 60, width - actions) }
    var pointsPerSecond: Double { (end - start) / last.timeIntervalSince(first) }
    struct Tick: Equatable { let date: Date, isDay: Bool, isNamed: Bool }
    /// Midnights, and the hours between them where there is room. Where days are close together, only some are named.
    func ticks(in part: ClosedRange<Date>) -> [Tick] {
        let calendar = Calendar.current, today = calendar.startOfDay(for: now), perDay = pointsPerSecond * 86_400
        let every = [1, 2, 3, 7].first { perDay * Double($0) >= 38 } ?? 14, hours = perDay >= 336 ? 3 : perDay >= 168 ? 6 : perDay >= 84 ? 12 : 24
        let from = Int((part.lowerBound.timeIntervalSince(today) / 86_400).rounded(.down)) - 1, to = Int((part.upperBound.timeIntervalSince(today) / 86_400).rounded(.up)) + 1
        return (from...to).flatMap { offset -> [Tick] in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return [] }
            return stride(from: 0, to: 24, by: hours).compactMap { hour in
                guard let date = hour == 0 ? day : calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day), date > part.lowerBound, date < part.upperBound else { return nil }
                return Tick(date: date, isDay: hour == 0, isNamed: hour > 0 || offset % every == 0)
            }
        }
    }
    /// What is drawn at once: everything, or, where that would be very wide, what is on show and as much on either side.
    /// It changes from page to page rather than with every move.
    func part(moved: CGFloat) -> ClosedRange<Date> {
        let window = last.timeIntervalSince(first), whole = latest.timeIntervalSince(earliest)
        guard whole > max(window * 3, 2_000 / pointsPerSecond) else { return earliest...latest }
        let page = (date(start - moved).timeIntervalSince(earliest) / window).rounded(.down)
        let from = max(earliest, earliest.addingTimeInterval((page - 1) * window))
        return from...max(from, min(latest, earliest.addingTimeInterval((page + 2) * window)))
    }
    /// How far everything can be moved to the right, towards the past, and to the left.
    func clamp(_ shift: CGFloat) -> CGFloat { min(start - x(earliest), max(end - x(latest), shift)) }
    func x(_ date: Date) -> CGFloat { start + date.timeIntervalSince(first) * pointsPerSecond }
    func date(_ x: CGFloat) -> Date { first.addingTimeInterval((x - start) / pointsPerSecond) }
    func bar(_ row: Row) -> CGRect { CGRect(x: start, y: row.y + (row.height - Self.bar) / 2, width: end - start, height: Self.bar) }
    static func y(_ remaining: Double, in bar: CGRect) -> CGFloat { bar.maxY - bar.height * remaining / 100 }
    /// Marks of resets on the axis, so far apart that they can be told from each other.
    func marks(_ lane: CycleLane) -> [(at: Date, count: Int)] {
        guard lane.leads else { return [] }
        return (lane.source.resets?.marks(within: 16 / pointsPerSecond) ?? []).filter { $0.at > now && $0.at < latest }
    }
}

/// How far the time axis was moved, and how much closer it was brought. Kept apart from the chart: moving it neither draws the turns anew
/// nor touches the rows, and zooming draws only the turns.
@MainActor @Observable final class CycleSlide {
    /// In time rather than points, so that another width of the window keeps the place.
    private var seconds: TimeInterval = 0
    /// Two shows half as many days as usual.
    private var scale = 1.0
    private(set) var isAway = false
    @ObservationIgnored var isDragged = false
    @ObservationIgnored private var glide: CycleGlide?

    func geometry(_ usual: CycleGeometry) -> CycleGeometry { usual.zoomed(scale) }
    /// Everything below goes by the geometry as it is shown.
    func points(in geometry: CycleGeometry) -> CGFloat { geometry.clamp(seconds * geometry.pointsPerSecond) }
    func place(at points: CGFloat, in geometry: CycleGeometry) {
        let next = geometry.clamp(points) / geometry.pointsPerSecond, away = scale != 1 || abs(next * geometry.pointsPerSecond) >= 1
        if seconds != next { seconds = next }
        if isAway != away { isAway = away }
        #if ONBOARDING_PREVIEW
        Self.shown = next * geometry.pointsPerSecond; Self.days = geometry.last.timeIntervalSince(geometry.first) / 86_400
        Self.middle = geometry.date((geometry.start + geometry.end) / 2 - Self.shown)
        #endif
    }
    #if ONBOARDING_PREVIEW
    static var shown: CGFloat = 0, days = 0.0, middle = Date.distantPast
    #endif
    /// Brings the days closer or farther away. The moment under the fingers stays there.
    func zoom(by factor: Double, at x: CGFloat, in usual: CycleGeometry) {
        let before = geometry(usual), date = before.date(x - points(in: before)), next = usual.limit(scale * factor)
        guard next != scale else { return }
        scale = next
        let after = geometry(usual)
        place(at: x - after.x(date), in: after)
    }
    /// Stops where it is, as soon as someone takes hold of it.
    func hold() { glide?.stop(); glide = nil }
    /// Goes on after a throw.
    func glide(to points: CGFloat, in usual: CycleGeometry) {
        let shown = geometry(usual), from = self.points(in: shown), to = shown.clamp(points)
        run(for: 0.45) { [weak self] in self?.place(at: from + (to - from) * $0, in: shown) }
    }
    /// Back to the usual days around now.
    func home(in usual: CycleGeometry, animated: Bool) {
        let shown = geometry(usual), closer = log(scale), from = shown.x(usual.now) + points(in: shown), to = usual.x(usual.now)
        guard animated else { hold(); scale = 1; place(at: 0, in: usual); return }
        run(for: 0.4) { [weak self] progress in
            guard let self else { return }
            scale = progress < 1 ? exp(closer * (1 - progress)) : 1
            let now = geometry(usual)
            place(at: progress < 1 ? from + (to - from) * progress - now.x(usual.now) : 0, in: now)
        }
    }
    /// Days and place change together with every frame. An animation of the views would draw one ahead of the other.
    private func run(for duration: TimeInterval, _ step: @escaping (Double) -> Void) { hold(); glide = CycleGlide(for: duration, step) }
}
/// Calls with every frame of the screen, quickly at first and slowly towards the end.
@MainActor private final class CycleGlide: NSObject {
    private var link: CADisplayLink?, began: CFTimeInterval?
    private let duration: TimeInterval, step: (Double) -> Void
    init(for duration: TimeInterval, _ step: @escaping (Double) -> Void) {
        self.duration = duration; self.step = step
        super.init()
        link = NSScreen.main?.displayLink(target: self, selector: #selector(tick))
        if let link { link.add(to: .main, forMode: .common) } else { step(1) }
    }
    @objc private func tick(_ link: CADisplayLink) {
        let began = began ?? link.timestamp, progress = min(1, (link.timestamp - began) / duration)
        self.began = began
        if progress >= 1 { stop() }
        step(1 - pow(1 - progress, 3))
    }
    func stop() { link?.invalidate(); link = nil }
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
    func clear(_ row: CycleGeometry.Row? = nil) { if self.row != nil, row == nil || self.row?.id == row?.id { self.row = nil; target = nil } }
    /// Finds out what lies under the pointer on the time axis: a mark of a reset, a turn, or the room of an untouched quota.
    func rest(at x: CGFloat, moved: CGFloat, in row: CycleGeometry.Row, _ geometry: CycleGeometry, usage: (QuotaCycle, CycleLane) -> CycleUsage?) {
        guard let lane = row.lane else { return }
        let date = geometry.date(x - moved)
        if geometry.marks(lane).contains(where: { abs(geometry.x($0.at) + moved - x) <= 9 }) { show(.resets, in: row, x: x) }
        else if let turn = lane.turns.last(where: { $0.start <= date && $0.end >= date }) {
            // What a turn took is added up once, not with every move of the pointer.
            if case .turn(let shown, let known) = target, self.row?.id == row.id, shown == turn { show(.turn(turn, known), in: row, x: x) }
            else { show(.turn(turn, usage(turn, lane)), in: row, x: x) }
        } else if lane.window?.notStarted == true, date > geometry.now { show(.idle, in: row, x: x) }
        else { clear(row) }
    }
}

/// Every source with what is left of its quotas, and the turns of the long ones side by side: the past days, what is left now, and how far it lasts.
/// The time axis moves sideways, to earlier weeks and to those ahead, and shows more or fewer days with two fingers.
struct CyclesCard: View {
    @ObservedObject var model: SnapshotController
    let sources: [SourcePresentation]
    /// Source → window → its turns, oldest first. Nil until they have been read.
    let turns: [String: [String: [QuotaCycle]]]?
    let now: Date
    let width: CGFloat
    let text: WindowText
    @State private var hover = CycleHover()
    @State private var slide = CycleSlide()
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
    /// Sources whose turns have not arrived yet.
    @State private var late: Set<String> = []
    private func known(_ id: String) -> [String: [QuotaCycle]] { late.contains(id) ? [:] : turns?[id] ?? [:] }
    #else
    private func known(_ id: String) -> [String: [QuotaCycle]] { turns?[id] ?? [:] }
    #endif

    var body: some View {
        let groups = SourceGroup.grouping(sources), connected = groups.map(\.id)
        let lanes = Dictionary(uniqueKeysWithValues: sources.map { source in (source.id, model.enabled(source.id) ? CycleLane.lanes(of: source, turns: known(source.id)) : [.paused(source)]) })
        // Room for "Switch" only where some account can be switched at all.
        let geometry = CycleGeometry(groups, lanes: lanes, width: width - 2 * Self.padding, actions: model.accounts.isEmpty ? 4 : 60, now: now)
        // One colour an AI helps to tell several apart. A chart of one has nothing to tell.
        let drawn = groups.filter { group in group.sources.contains { lanes[$0.id]?.contains { !$0.turns.isEmpty } == true } }.map(\.id)
        let colors = Dictionary(uniqueKeysWithValues: connected.map { ($0, drawn.count > 1 ? ServiceInk.color($0, among: connected, scheme) : ServiceInk.alone) })
        OverviewCard(padding: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    CardTitle(title: text("Quotas and cycles"))
                    InfoButton(text: text("Each bar is one cycle of a quota, and its height is what was left. The dashed line goes on at the current pace, the dashed frame is the next cycle. Costs are estimated from the logs on this Mac with public API rates.") + "\n\n" + text("Swipe sideways or drag the bars to see earlier weeks. Pinch with two fingers to see more or fewer days."))
                    Spacer(minLength: 8)
                    CycleHome(slide: slide, geometry: geometry, title: text("Restore default"))
                }.padding(.horizontal, Self.padding).padding(.top, 13)
                ZStack(alignment: .topLeading) {
                    if geometry.hasAxis {
                        CycleStrip(slide: slide, usual: geometry, colors: colors, text: text, progress: revealed ? 1 : 0)
                        CycleDates(slide: slide, usual: geometry, text: text)
                        AxisGestures(beside: (geometry.start, geometry.width - geometry.end), move: { move(by: $0, geometry) }, zoom: { hover.clear(); slide.hold(); slide.zoom(by: $0, at: geometry.start + $1, in: geometry) }).frame(width: geometry.end - geometry.start, height: geometry.height).offset(x: geometry.start).accessibilityHidden(true)
                    }
                    if geometry.hasRings {
                        Text(text("5H")).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
                            .frame(width: CycleGeometry.ring + 12, height: 14).offset(x: geometry.ringCenter - CycleGeometry.ring / 2 - 6, y: 2).accessibilityHidden(true)
                    }
                    ForEach(geometry.rows) { row in
                        CycleRow(model: model, row: row, geometry: geometry, hover: hover, slide: slide, text: text, usage: { usage(of: $0, in: $1) }, switchTo: { requested = $0; confirming = true })
                            .frame(width: geometry.width, height: row.height).offset(y: row.y)
                    }
                    CycleHoverLayer(hover: hover, slide: slide, usual: geometry, colors: colors, text: text, cause: { model.cause(of: $0, in: $1, among: sources, turns: turns ?? [:]) })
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
            guard let place = note.object as? [String] else { return }
            if place.first == "late" { late = Set(sources.prefix(Int(place[1]) ?? 0).map(\.id)); return }
            // "zoom,2,-24" brings the day before twice as close.
            if place.first == "zoom" { slide.zoom(by: Double(place[1]) ?? 1, at: geometry.x(now.addingTimeInterval((Double(place[2]) ?? 0) * 3_600)), in: geometry); return }
            let usual = geometry, geometry = slide.geometry(usual)
            if place.first == "slide" { slide.place(at: -(Double(place[1]) ?? 0) * 3_600 * geometry.pointsPerSecond, in: geometry); return }
            guard let index = place.first.flatMap({ Int($0) }), geometry.rows.indices.contains(index) else { return }
            if let hours = Double(place[1]) { hover.rest(at: geometry.x(now.addingTimeInterval(hours * 3_600)) + slide.points(in: geometry), moved: slide.points(in: geometry), in: geometry.rows[index], geometry, usage: usage) }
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
    private func move(by points: CGFloat, _ geometry: CycleGeometry) { let shown = slide.geometry(geometry); hover.clear(); slide.hold(); slide.place(at: slide.points(in: shown) + points, in: shown) }
    private func usage(of turn: QuotaCycle, in lane: CycleLane) -> CycleUsage? { model.usage(of: turn, in: lane, among: sources, turns: turns ?? [:], now: now) }
}

// MARK: Moving

/// Leads back to the usual days around now once the axis shows others.
private struct CycleHome: View {
    let slide: CycleSlide
    let geometry: CycleGeometry
    let title: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        if slide.isAway {
            Button(title) { slide.home(in: geometry, animated: !reduceMotion) }
                .buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(QuotaClockColors.accent)
        }
    }
}
/// The drawing behind a window as wide as the axis. It holds more than is on show and is only moved.
private struct CycleStrip: View {
    let slide: CycleSlide
    let usual: CycleGeometry
    let colors: [String: Color]
    let text: WindowText
    let progress: Double
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let geometry = slide.geometry(usual), moved = slide.points(in: geometry), part = geometry.part(moved: moved)
        let width = geometry.end - geometry.start, fade = 10 / width
        CycleDrawing(geometry: geometry, part: part, colors: colors, scheme: scheme, text: text, progress: progress).equatable()
            .offset(x: geometry.x(part.lowerBound) - geometry.start + moved)
            .frame(width: width, height: geometry.height, alignment: .topLeading)
            // Whatever goes on beyond the edge fades out there.
            .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: fade), .init(color: .black, location: 1 - fade), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing) }
            .offset(x: geometry.start).allowsHitTesting(false)
    }
}
/// The dates above the axis. They move with it and are left out as soon as they would be cut off.
private struct CycleDates: View {
    let slide: CycleSlide
    let usual: CycleGeometry
    let text: WindowText
    private var geometry: CycleGeometry { slide.geometry(usual) }
    var body: some View {
        let geometry = geometry, moved = slide.points(in: geometry), now = geometry.x(geometry.now) + moved
        let label = text("Now"), half = Sketch.size(of: label, .systemFont(ofSize: 10.5, weight: .medium)).width / 2
        ZStack(alignment: .topLeading) {
            ForEach(geometry.ticks(in: geometry.date(geometry.start - moved - 40)...geometry.date(geometry.end - moved)).filter(\.isNamed), id: \.date) { tick in
                let name = text.date(tick.date, tick.isDay ? "MM/dd" : "HH:mm"), x = geometry.x(tick.date) + moved + 3
                let width = Sketch.size(of: name, .monospacedDigitSystemFont(ofSize: 10, weight: .regular)).width
                let isFree = x + width < now - half - 5 || x > now + half + 5
                Text(name).font(.system(size: 10)).monospacedDigit().foregroundStyle(tick.isDay ? .secondary : .tertiary).fixedSize().opacity(isFree ? shown(x, width) : 0).offset(x: x)
            }
            Text(label).font(.system(size: 10.5, weight: .medium)).fixedSize().opacity(shown(now - half, half * 2)).offset(x: now - half)
        }
        .frame(height: 18, alignment: .leading).accessibilityHidden(true).allowsHitTesting(false)
    }
    private func shown(_ x: CGFloat, _ width: CGFloat) -> Double { 1 - min(1, max(0, geometry.start - x, x + width - geometry.end) / 6) }
}
/// Takes sideways scrolling and pinching over the axis and leaves everything else to the page. Whatever a gesture begins as, it stays.
private struct AxisGestures: NSViewRepresentable {
    /// How far a pinch counts to the left and right of the axis, as it goes for nothing else there.
    let beside: (left: CGFloat, right: CGFloat)
    let move: (CGFloat) -> Void
    /// How much closer, and at which place of the axis.
    let zoom: (Double, CGFloat) -> Void
    func makeNSView(context: Context) -> Catcher { Catcher() }
    func updateNSView(_ view: Catcher, context: Context) { view.move = move; view.zoom = zoom; view.beside = beside }
    static func dismantleNSView(_ view: Catcher, coordinator: ()) { view.stop() }

    final class Catcher: NSView {
        var move: (CGFloat) -> Void = { _ in }, zoom: (Double, CGFloat) -> Void = { _, _ in }
        var beside: (left: CGFloat, right: CGFloat) = (0, 0)
        private var monitor: Any?, isPinched = false
        private enum Way { case open, sideways, upright }
        private var way = Way.open
        /// Clicks and the pointer belong to the rows.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow(); stop()
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .magnify]) { [weak self] event in
                (event.type == .magnify ? self?.pinched(event) : self?.takes(event)) == true ? nil : event
            }
        }
        func stop() { if let monitor { NSEvent.removeMonitor(monitor) }; monitor = nil }
        private func pinched(_ event: NSEvent) -> Bool {
            guard let window, event.window === window else { return false }
            let place = convert(event.locationInWindow, from: nil), seen = visibleRect.intersection(bounds)
            if event.phase.contains(.began) { isPinched = place.y >= seen.minY && place.y <= seen.maxY && place.x >= -beside.left && place.x <= bounds.maxX + beside.right }
            guard isPinched else { return false }
            if event.magnification != 0 { zoom(max(0.2, 1 + event.magnification), min(bounds.maxX, max(0, place.x))) }
            if !event.phase.isDisjoint(with: [.ended, .cancelled]) { isPinched = false }
            return true
        }
        private func takes(_ event: NSEvent) -> Bool {
            guard let window, event.window === window else { return false }
            let x = event.scrollingDeltaX, y = event.scrollingDeltaY
            // What is visible reaches beyond the view itself where nothing cuts it off.
            func isOver() -> Bool { visibleRect.intersection(bounds).contains(convert(event.locationInWindow, from: nil)) }
            // A wheel has no gestures, and turns sideways with Shift.
            if event.phase.isEmpty, event.momentumPhase.isEmpty {
                guard abs(x) > abs(y), isOver() else { return false }
                move(event.hasPreciseScrollingDeltas ? x : x * 12); return true
            }
            if !event.phase.isDisjoint(with: [.mayBegin, .began]) { way = .open }
            if way == .open, x != 0 || y != 0 { way = abs(x) > abs(y) && isOver() ? .sideways : .upright }
            guard way == .sideways else { return false }
            if x != 0 { move(x) }
            return true
        }
    }
}

// MARK: Drawing

/// Days, turns, pace and the line of now, drawn by hand: one view however many turns there are, and none of the memory that Swift Charts takes.
/// Drawn again only when what it shows changes. Plain shapes, not a Canvas: see `Sketch`.
private struct CycleDrawing: View, Animatable, Equatable {
    let geometry: CycleGeometry
    /// The time from one edge of the drawing to the other.
    let part: ClosedRange<Date>
    let colors: [String: Color]
    let scheme: ColorScheme
    let text: WindowText
    /// How far the turns have unfolded, from left to right.
    var progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }
    private static let dash = StrokeStyle(lineWidth: 1, dash: [3, 3])

    private func x(_ date: Date) -> CGFloat { geometry.x(date) - geometry.x(part.lowerBound) }
    private var width: CGFloat { x(part.upperBound) }
    private func isSeen(_ from: Date, _ to: Date) -> Bool { from < part.upperBound && to > part.lowerBound }
    private func bar(_ row: CycleGeometry.Row) -> CGRect { var bar = geometry.bar(row); bar.origin.x = 0; bar.size.width = width; return bar }

    var body: some View { SketchView(sketch: sketch).accessibilityHidden(true) }
    private var sketch: Sketch {
        let sketch = Sketch(size: CGSize(width: width, height: geometry.height))
        days(sketch.pen)
        for row in geometry.rows {
            guard let lane = row.lane else { continue }
            draw(lane, in: bar(row), color: colors[row.group.id] ?? ServiceInk.alone, sketch.pen)
        }
        if part.contains(geometry.now), let last = geometry.rows.last(where: { $0.lane?.window != nil }) {
            sketch.pen.stroke(line(x(geometry.now), geometry.axis - 6, last.y + last.height), .primary.opacity(0.85), lineWidth: 1.25)
        }
        return sketch
    }
    /// A line through every row with a time axis. A balance has none and is not crossed out.
    private var spans: [(from: CGFloat, to: CGFloat)] {
        var from = geometry.axis - 4, spans: [(from: CGFloat, to: CGFloat)] = []
        for row in geometry.rows {
            let to = row.y + row.height
            if row.lane.map({ $0.window != nil }) ?? true {
                if let last = spans.last, last.to == from { spans[spans.count - 1].to = to } else { spans.append((from, to)) }
            }
            from = to
        }
        return spans
    }
    private func line(_ x: CGFloat, _ from: CGFloat, _ to: CGFloat) -> Path { Path { $0.move(to: CGPoint(x: x, y: from)); $0.addLine(to: CGPoint(x: x, y: to)) } }

    private func days(_ pen: Sketch.Pen) {
        // All lines of a kind make one shape. Their number changes while zooming, and new shapes take longer than a frame.
        let isDense = geometry.pointsPerSecond * 86_400 < 9, spans = spans, ticks = geometry.ticks(in: part)
        for isDay in [true, false] {
            let lines = Path { path in
                for tick in ticks where tick.isDay == isDay && (tick.isNamed || !isDense) {
                    for span in spans { path.addRect(CGRect(x: x(tick.date) - 0.5, y: span.from, width: 1, height: span.to - span.from)) }
                }
            }
            pen.fill(lines, .primary.opacity(isDay ? 0.08 : 0.04))
        }
    }

    private func frame(from: Date, to: Date, in bar: CGRect) -> Path {
        let left = max(bar.minX, x(from)), right = min(bar.maxX, x(to) - 2)
        // Square where the turn goes on beyond the chart.
        let opens = x(from) < bar.minX - 1 ? 0.0 : 5, closes = x(to) > bar.maxX + 1 ? 0.0 : 5
        return Path(roundedRect: CGRect(x: left, y: bar.minY, width: max(2, right - left), height: bar.height),
                    cornerRadii: RectangleCornerRadii(topLeading: opens, bottomLeading: opens, bottomTrailing: closes, topTrailing: closes))
    }
    private func draw(_ lane: CycleLane, in bar: CGRect, color: Color, _ pen: Sketch.Pen) {
        let now = geometry.now, whole = pen
        var pen = pen; pen.owner = lane.id
        if progress < 1 { pen.clip(to: Path(CGRect(x: 0, y: bar.minY - 5, width: x(geometry.first) + (geometry.end - geometry.start) * progress, height: bar.height + 10))) }
        for turn in lane.turns where isSeen(turn.start, turn.end) {
            var pen = pen; pen.owner += " \(turn.start.timeIntervalSince1970)"
            let frame = frame(from: turn.start, to: turn.end, in: bar)
            pen.fill(frame, color.opacity(0.14)); pen.stroke(frame, color.opacity(0.28), lineWidth: 0.75)
            var inner = pen; inner.clip(to: frame)
            guard let first = turn.points.first, let last = turn.points.last else { continue }
            func place(_ point: QuotaCycle.Point) -> CGPoint { CGPoint(x: x(point.at), y: CycleGeometry.y(point.remaining, in: bar)) }
            // Nothing was recorded before the first reading, only that it began full.
            if turn.beginsFull, first.at.timeIntervalSince(turn.start) > 3_600 {
                let way = Path { $0.move(to: CGPoint(x: x(turn.start), y: bar.minY)); $0.addLine(to: place(first)) }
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
        let size = Sketch.size(of: figure, Sketch.serif(15)), place = CGRect(x: x(now) + 7, y: bar.midY - size.height / 2, width: size.width, height: size.height)
        // The lines ahead leave room for the figure instead of running through it.
        ahead.clip(to: Path(place.insetBy(dx: -4, dy: -1)), inverse: true)
        pacing.clip(to: Path(CGRect(x: place.maxX + 5, y: bar.minY - 4, width: max(0, bar.maxX - place.maxX), height: bar.height + 8)))
        if let reset = window.resetAt, let duration = window.duration, duration > 18_000 {
            if window.notStarted, isSeen(now, now.addingTimeInterval(duration)) { ahead.stroke(self.frame(from: now, to: now.addingTimeInterval(duration), in: bar), color.opacity(0.55), style: Self.dash) }
            else if !window.notStarted, reset > now {
                if reset < geometry.latest.addingTimeInterval(-3 * 3_600), isSeen(reset, reset.addingTimeInterval(duration)) { ahead.stroke(self.frame(from: reset, to: reset.addingTimeInterval(duration), in: bar), color.opacity(0.55), style: Self.dash) }
                if let pace = window.pace {
                    let end = end(of: window, pace, until: reset, duration: duration), from = CGPoint(x: x(now), y: CycleGeometry.y(window.remaining, in: bar))
                    pacing.stroke(Path { $0.move(to: from); $0.addLine(to: CGPoint(x: x(end.at), y: CycleGeometry.y(end.left, in: bar))) }, color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    if end.left <= 0 { pacing.fill(Path(ellipseIn: CGRect(x: x(end.at) - 2.5, y: bar.maxY - 2.5, width: 5, height: 5)), color) }
                }
            }
        }
        for mark in geometry.marks(lane) where part.contains(mark.at) {
            let x = x(mark.at)
            ahead.stroke(line(x, bar.minY + 6, bar.maxY), .primary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            let ticket = CGRect(x: x - 8, y: bar.minY - 4, width: 16, height: 10)
            pen.fill(TicketShape().path(in: ticket), .primary.opacity(0.72))
            if mark.count > 1 { pen.draw(Text("\(mark.count)").font(.system(size: 8, weight: .semibold)).foregroundStyle(scheme == .dark ? Color.black : .white), at: CGPoint(x: ticket.midX, y: ticket.midY)) }
        }
        guard part.contains(now) else { return }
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
    let slide: CycleSlide
    let text: WindowText
    let usage: (QuotaCycle, CycleLane) -> CycleUsage?
    let switchTo: (ProviderAccount) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false
    /// Where the axis stood when dragging began.
    @State private var grabbed: CGFloat?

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
                guard case .active(let point) = phase, !slide.isDragged else { hover.clear(row); return }
                let shown = slide.geometry(geometry)
                hover.rest(at: point.x + geometry.names + CycleGeometry.ring, moved: slide.points(in: shown), in: row, shown, usage: usage)
            }.gesture(DragGesture(minimumDistance: 4).onChanged { drag in
                let shown = slide.geometry(geometry), from = grabbed ?? slide.points(in: shown)
                if grabbed == nil { grabbed = from; slide.isDragged = true; slide.hold(); hover.clear() }
                slide.place(at: from + drag.translation.width, in: shown)
            }.onEnded { drag in
                let shown = slide.geometry(geometry), to = (grabbed ?? slide.points(in: shown)) + drag.predictedEndTranslation.width
                grabbed = nil; slide.isDragged = false
                if reduceMotion { slide.place(at: to, in: shown) } else { slide.glide(to: to, in: geometry) }
            })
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
    let slide: CycleSlide
    let usual: CycleGeometry
    private var geometry: CycleGeometry { slide.geometry(usual) }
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
        let moved = slide.points(in: geometry), left = max(bar.minX, geometry.x(turn.start) + moved), right = min(bar.maxX, geometry.x(turn.end) + moved - 2)
        let under = geometry.date(hover.x - moved), value = turn.remaining(at: min(under, geometry.now))
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 5).strokeBorder(color, lineWidth: 1.5).frame(width: max(2, right - left), height: bar.height).offset(x: left, y: bar.minY)
            Rectangle().fill(Color.primary.opacity(0.7)).frame(width: 1, height: bar.height).offset(x: hover.x, y: bar.minY)
            if let value, under <= geometry.now {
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
        let date = geometry.date(hover.x - slide.points(in: geometry))
        if date < geometry.now.addingTimeInterval(-3_600), let value = turn.remaining(at: date) { line(text("Left at %@", text.date(date, "MM/dd HH:mm")), QuotaFormat.percentage(value)) }
        ForEach(text.notes(on: turn, cause(turn, lane), service: lane.source.title), id: \.self) { note($0) }
        if turn.isRunning, case .runsOut(let end) = lane.window?.pace, end > geometry.now { note(text("At this pace, the limit runs out around %@.", text.clock(end))) }
        if turn.isRunning, lane.source.isStale, let read = lane.source.updatedAt { note(text.updated(read, now: geometry.now)) }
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
