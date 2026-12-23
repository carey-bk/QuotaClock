import SwiftUI
import QuotaCore

extension SnapshotController {
    /// The published figures of a source, or an empty stand-in while it has none.
    func quota(_ id: String) -> ProviderQuota {
        if let provider = snapshot?.providers.first(where: { $0.id == id }) { return provider }
        let account = accounts.first { $0.sourceID == id }
        var value = ProviderQuota(id: id, displayName: providerBaseName(id), planName: account?.plan, limits: [], lastUpdated: .distantPast)
        value.displayPreference = platform.preference(id)
        if let account {
            value.account = account.presentation(currentIdentity: currentIdentity(of: account))
            value.accountLabel = AccountLabel.masked(account.email)
            value.products = [ProductQuota(id: account.productID, providerID: account.providerID, displayName: account.descriptor.displayName, meters: [], at: .distantPast)]
        }
        return value
    }
    /// The product whose figures a source shows, and under which its history is kept.
    func productID(_ id: String) -> String {
        accounts.first { $0.sourceID == id }?.productID ?? quota(id).selectedProduct?.id ?? customAPIs.first { $0.providerID == id }?.productID ?? id
    }
    /// Source → window → its turns, from the recorded histories.
    func turns(of sources: [SourcePresentation], now: Date) async -> [String: [String: [QuotaCycle]]] {
        var found: [String: [String: [QuotaCycle]]] = [:]
        for source in sources { found[source.id] = QuotaCycle.turns(of: source, history: await coordinator?.history(productID(source.id)) ?? QuotaHistory(), now: now) }
        return found
    }
    /// What a turn took. Logs do not tell the quotas of one source apart, so only its main one has a cost.
    func usage(of turn: QuotaCycle, in lane: CycleLane, among sources: [SourcePresentation], turns: [String: [String: [QuotaCycle]]], now: Date) -> CycleUsage? {
        guard lane.leads, let window = lane.window else { return nil }
        let others = sources.filter { $0.id != lane.source.id }.map { other in
            (source: other, cycles: CycleLane.lanes(of: other, turns: turns[other.id] ?? [:]).first?.turns ?? [])
        }
        return activity.usage(of: turn, source: lane.source, cycles: turns[lane.source.id]?[window.id] ?? lane.turns, others: others, now: now)
    }
    /// Why a turn ended early, as far as the other accounts of the service tell.
    func cause(of turn: QuotaCycle, in lane: CycleLane, among sources: [SourcePresentation], turns: [String: [String: [QuotaCycle]]]) -> QuotaCycle.Cause? {
        let service = DisplaySourceID.provider(of: lane.source.familyID)
        return turn.cause(among: sources.filter { $0.id != lane.source.id && DisplaySourceID.provider(of: $0.familyID) == service }
            .map { CycleLane.lanes(of: $0, turns: turns[$0.id] ?? [:]).first?.turns ?? [] })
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
        // Under its service's heading a login without a nickname is named by its address, instead of the service again.
        let named = grouped && source.nickname == nil && source.isCurrentLogin != nil ? label : nil
        VStack(alignment: .leading, spacing: 1) {
            Group {
                if grouped, let nickname = source.nickname ?? named { Text(nickname).italic() }
                else if let nickname = source.nickname {
                    Text("\(Text(source.title)) \(Text(nickname).font(.system(size: size * 0.86, design: .serif)).italic())")
                } else { Text(source.title) }
            }.font(.system(size: size, design: .serif)).lineLimit(1).minimumScaleFactor(0.8)
            if let label, named == nil { Text(label).font(.system(size: size > 20 ? 12 : 10)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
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
/// A service's own colours, only where a service is being chosen.
struct ServiceLogo: View {
    let id: String
    let name: String
    var size: CGFloat = 26
    private var asset: (name: String, template: Bool, inset: CGFloat)? {
        guard let asset = ProviderCatalog.asset(id) else { return nil }
        return switch asset {
        case "ProviderKimi", "ProviderGLM": (asset + "App", false, 0)
        case "ProviderOpenAI": (asset, true, 0.19)
        // Marks that are black on white, or white on black.
        case _ where asset.hasPrefix("Service"): (asset, true, 0.19)
        default: (asset + "Color", false, 0.19)
        }
    }
    var body: some View {
        Group {
            if let asset { Image(asset.name).resizable().renderingMode(asset.template ? .template : .original).scaledToFit().padding(size * asset.inset) }
            else { Text(String(name.prefix(1))).font(.system(size: size * 0.5, weight: .semibold)).foregroundStyle(.secondary) }
        }.frame(width: size, height: size).background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6)).accessibilityHidden(true)
    }
}
/// As tall as what it holds, up to what fits any screen; from there on it scrolls.
struct FittingScroll<Content: View>: View {
    var limit: CGFloat = 520
    @ViewBuilder let content: () -> Content
    @State private var height: CGFloat = 160
    var body: some View {
        ScrollView {
            content().padding(.horizontal, 20).padding(.vertical, 2).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }.frame(height: min(height, limit)).scrollBounceBehavior(.basedOnSize)
    }
}
/// Dialogs do not keep the app from quitting, which an update or the Mac shutting down asks for.
enum QuittableSheets {
    @MainActor private static var observer: Any?
    @MainActor static func use() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: NSWindow.willBeginSheetNotification, object: nil, queue: .main) { note in
            // The window has its dialog only after this.
            DispatchQueue.main.async { (note.object as? NSWindow)?.sheets.forEach { $0.preventsApplicationTerminationWhenModal = false } }
        }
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
/// Thin scroll bars that lie over the page and go away after scrolling, also with a mouse attached, where the system
/// would otherwise show wide ones all the time. Whoever chose "always" in System Settings keeps those.
enum ThinScrollers {
    static func use() { UserDefaults.standard.register(defaults: ["AppleShowScrollBars": "WhenScrolling"]) }
    /// What a wide scroll bar takes from a page. A page that keeps this for itself pushes half the bar out of the window.
    @MainActor static var taken: CGFloat { NSScroller.preferredScrollerStyle == .legacy ? NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy) : 0 }
    /// Goes behind what a scroll view holds and makes its bar thinner still.
    struct Finest: NSViewRepresentable {
        func makeNSView(context: Context) -> NSView { Finder() }
        func updateNSView(_ view: NSView, context: Context) { }
        private final class Finder: NSView {
            override func viewDidMoveToWindow() {
                super.viewDidMoveToWindow()
                if window != nil { DispatchQueue.main.async { [weak self] in self?.enclosingScrollView?.verticalScroller?.controlSize = .small } }
            }
        }
    }
}
/// A few choices side by side, the chosen one shaded.
struct ChoicePills<Value: Hashable>: View {
    let choices: [(value: Value, title: String)]
    @Binding var selection: Value
    var body: some View {
        HStack(spacing: 2) {
            ForEach(choices, id: \.value) { choice in
                let chosen = selection == choice.value
                Button { selection = choice.value } label: {
                    Text(choice.title).font(.system(size: 10.5, weight: chosen ? .semibold : .regular)).foregroundStyle(chosen ? .primary : .secondary)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(Color.primary.opacity(chosen ? 0.08 : 0), in: Capsule()).contentShape(Capsule()).fixedSize()
                }.buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
}
/// Pieces of text one after the other, as many to a line as fit.
struct FlowLayout: Layout {
    var spacing: CGFloat = 14, lineSpacing: CGFloat = 5
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let placed = places(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? placed.width, height: placed.height)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        for (view, place) in zip(subviews, places(subviews, width: bounds.width).origins) { view.place(at: CGPoint(x: bounds.minX + place.x, y: bounds.minY + place.y), proposal: .unspecified) }
    }
    private func places(_ subviews: Subviews, width: CGFloat) -> (origins: [CGPoint], width: CGFloat, height: CGFloat) {
        var origins: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += line + lineSpacing; line = 0 }
            origins.append(CGPoint(x: x, y: y)); widest = max(widest, x + size.width)
            x += size.width + spacing; line = max(line, size.height)
        }
        return (origins, widest, y + line)
    }
}

// MARK: Quota marks

/// What is left of a short window, as a ring around the number. Grey like every other bar: only a low quota has a colour.
struct QuotaRing: View {
    let remaining: Double
    var size: CGFloat = 30
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let tint = QuotaTone(remaining: remaining).color(scheme), line = size * 0.095
        ZStack {
            Circle().inset(by: line / 2).stroke(Color.primary.opacity(0.12), lineWidth: line)
            Circle().inset(by: line / 2).trim(from: 0, to: min(1, max(0, remaining / 100)))
                .stroke(tint ?? Color.primary.opacity(0.6), style: StrokeStyle(lineWidth: line, lineCap: .round)).rotationEffect(.degrees(-90))
            Text(QuotaFormat.percentage(remaining).dropLast()).font(.system(size: size * 0.37, design: .serif)).monospacedDigit().foregroundStyle(tint ?? .primary)
        }.frame(width: size, height: size)
    }
}
/// A ticket with a notch on either side, 24 by 14.
struct TicketShape: Shape {
    func path(in rect: CGRect) -> Path {
        let notch = rect.height * 0.18
        func hole(_ x: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - notch, y: rect.midY - notch, width: notch * 2, height: notch * 2)) }
        return Path(roundedRect: rect, cornerRadius: rect.height * 0.16).subtracting(hole(rect.minX)).subtracting(hole(rect.maxX))
    }
}
/// Resets a source can still use, with how many there are.
struct ResetTicket: View {
    let count: Int
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Text("\(count)").font(.system(size: 10, weight: .semibold)).monospacedDigit().foregroundStyle(scheme == .dark ? Color.black : .white)
            .padding(.horizontal, 7).frame(minWidth: 23, minHeight: 14).background(Color.primary.opacity(0.72), in: TicketShape())
    }
}
/// The ticket beside a name, with its list while the pointer rests on it.
struct ResetBadge: View {
    let resets: UnusedResets
    let now: Date
    let text: WindowText
    @State private var hovered = false
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ResetTicket(count: resets.count).padding(.vertical, 6).contentShape(Rectangle()).onHover { hovered = $0 }
            .overlay(alignment: .topLeading) {
                if hovered { ResetList(resets: resets, now: now, text: text).floatingCard(scheme).frame(width: 244).fixedSize().offset(y: 28).allowsHitTesting(false) }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel(ResetList.spoken(resets, now: now, text: text))
    }
}
extension View {
    /// The look of a small card that floats above the page.
    func floatingCard(_ scheme: ColorScheme) -> some View {
        font(.system(size: 11)).padding(.horizontal, 12).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading)
            .background(scheme == .dark ? Color(white: 0.16) : .white, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.primary.opacity(0.16), lineWidth: 0.75))
            .shadow(color: .black.opacity(scheme == .dark ? 0.45 : 0.14), radius: 10, y: 4)
    }
}
/// Every reset one by one with the time it has left, the soonest first.
struct ResetList: View {
    let resets: UnusedResets
    let now: Date
    let text: WindowText
    private static let most = 8
    var body: some View {
        let more = max(0, resets.cards.count - Self.most)
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(text("Reset credits")).font(.system(size: 12, weight: .semibold))
                Spacer(minLength: 12)
                Text("×\(resets.count)").font(.system(size: 12, design: .serif)).monospacedDigit().foregroundStyle(.secondary)
            }
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 4) {
                ForEach(Array(resets.cards.prefix(Self.most).enumerated()), id: \.offset) { index, card in
                    GridRow {
                        Text(text("No. %d", index + 1)).foregroundStyle(.secondary)
                        if let end = card.expiresAt {
                            Text(QuotaFormat.countdown(to: end, now: now)).font(.system(size: 13.5, design: .serif)).monospacedDigit()
                            Text(text.date(end, "MM/dd HH:mm")).monospacedDigit().foregroundStyle(.secondary).gridColumnAlignment(.trailing).frame(maxWidth: .infinity, alignment: .trailing)
                        } else { Text(text("No expiry date")).foregroundStyle(.secondary).gridCellColumns(2) }
                    }
                }
            }
            if resets.undated + more > 0 { Text(text("%d without details", resets.undated + more)).foregroundStyle(.secondary) }
        }.font(.system(size: 11)).lineLimit(1)
    }
    /// The same, spoken.
    static func spoken(_ resets: UnusedResets, now: Date, text: WindowText) -> String {
        ([text("Reset credits") + " \(resets.count)"] + resets.cards.prefix(most).map { card in
            card.expiresAt.map { QuotaFormat.countdown(to: $0, now: now) } ?? text("No expiry date")
        }).joined(separator: ", ")
    }
}
extension WindowText {
    /// What a turn was about where its dates alone would puzzle: another account, or a reset before its time.
    func notes(on turn: QuotaCycle, _ cause: QuotaCycle.Cause?, service: String) -> [String] {
        var notes: [String] = []
        if !turn.beginsFull { notes.append(self("This account was first used here on %1$@. Its cycle began on %2$@.", date(turn.start, "MM/dd HH:mm"), date(turn.began, "MM/dd HH:mm"))) }
        if turn.ending == .cut { notes.append(self("Another account was signed in on %@.", date(turn.end, "MM/dd HH:mm"))) }
        if turn.ending == .early {
            let reason = switch cause {
            case .reset: self("Reset early with a reset credit")
            case .everyone: self("Reset early, all %@ accounts at the same time", service)
            case .alone: self("Reset early, only this account. That is usually a reset credit.")
            case nil: self("Reset early")
            }
            notes.append(reason)
        }
        return notes
    }
    /// The chosen unit first and the other one second. A cost that nobody can tell stays open, or away when it comes second.
    func figures(_ tokens: Int64, _ cost: CostEstimate?, _ unit: UsageUnit, compact: Bool = false) -> (main: String, other: String?) {
        let price = cost.flatMap { $0.hasValue ? self.cost($0, compact: compact, approx: !compact && $0.usd > 0) : nil }
        return unit == .tokens ? (self.tokens(tokens), price) : (price ?? "—", self.tokens(tokens))
    }
}

// MARK: Sketch

/// Paths and labels laid out the way a Canvas would draw them, shown as plain shapes.
/// A Canvas renders into its own pool of full-size textures, which grows to about 200 MB as soon as one is on screen.
final class Sketch {
    struct Mark: Identifiable {
        /// Shapes are told apart by their colour too. One that is used again for another colour may go on showing the old one.
        struct ID: Hashable { let owner: String, index: Int, color: Color }
        let id: ID, path: Path
        var color: Color { id.color }
    }
    struct Label { let text: Text, at: CGPoint, anchor: UnitPoint, opacity: Double }
    fileprivate(set) var marks: [Mark] = []
    private var counts: [String: Int] = [:]
    fileprivate(set) var labels: [Label] = []
    let size: CGSize
    init(size: CGSize) { self.size = size }
    var pen: Pen { Pen(sketch: self) }

    /// Draws into the sketch like a graphics context: copies keep their own clip and opacity.
    struct Pen {
        let sketch: Sketch
        var opacity = 1.0
        /// What the following shapes belong to. When something appears before them, shapes of a named owner stay the same ones instead of being made anew.
        var owner = ""
        private var clip: Path?
        init(sketch: Sketch) { self.sketch = sketch }
        mutating func clip(to path: Path, inverse: Bool = false) {
            let area = inverse ? Path(CGRect(origin: .zero, size: sketch.size).insetBy(dx: -40, dy: -40)).subtracting(path) : path
            clip = clip.map { $0.intersection(area) } ?? area
        }
        func fill(_ path: Path, _ color: Color) {
            guard !path.isEmpty else { return }
            sketch.add(clip.map { path.intersection($0) } ?? path, color.opacity(opacity), of: owner)
        }
        func stroke(_ path: Path, _ color: Color, style: StrokeStyle) { fill(path.strokedPath(style), color) }
        func stroke(_ path: Path, _ color: Color, lineWidth: CGFloat) { stroke(path, color, style: StrokeStyle(lineWidth: lineWidth)) }
        func draw(_ text: Text, at point: CGPoint, anchor: UnitPoint = .center) {
            sketch.labels.append(Label(text: text, at: point, anchor: anchor, opacity: opacity))
        }
    }
    fileprivate func add(_ path: Path, _ color: Color, of owner: String) {
        guard !path.isEmpty else { return }
        marks.append(Mark(id: Mark.ID(owner: owner, index: counts[owner, default: 0], color: color), path: path)); counts[owner, default: 0] += 1
    }
    static func size(of string: String, _ font: NSFont) -> CGSize { (string as NSString).size(withAttributes: [.font: font]) }
    static func serif(_ size: CGFloat) -> NSFont {
        let base = NSFont.systemFont(ofSize: size)
        return base.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    }
}

struct SketchView: View {
    let sketch: Sketch
    private struct Outline: Shape { let path: Path; func path(in rect: CGRect) -> Path { path } }
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(sketch.marks) { Outline(path: $0.path).fill($0.color) }
            ForEach(sketch.labels.indices, id: \.self) { index in
                let label = sketch.labels[index]
                label.text.fixedSize().opacity(label.opacity)
                    .alignmentGuide(.leading) { $0.width * label.anchor.x - label.at.x }
                    .alignmentGuide(.top) { $0.height * label.anchor.y - label.at.y }
            }
        }
        .frame(width: sketch.size.width, height: sketch.size.height, alignment: .topLeading)
    }
}

