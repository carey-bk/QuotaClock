import SwiftUI
import QuotaCore

/// The overview, every connected source, and embedded settings in one unified window.
struct MainWindowView: View {
    /// Until the window is given another size: lower than the screen of a MacBook, with room around it.
    static let defaultSize = CGSize(width: 1000, height: 800)
    @ObservedObject var model: SnapshotController
    @ObservedObject private var navigator = AppNavigator.shared
    @State private var tick = 0
    @Bindable private var choices = DisplayChoices.shared
    private var t: WindowText { WindowText(language: model.preferences.language) }
    var body: some View {
        let now = Date(), sources = model.sources(now: now)
        let shown: SourcePresentation? = if case .source(let id) = navigator.destination { sources.first { $0.id == id } } else { nil }
        let inSettings = navigator.destination.isSettings, knowsCosts = model.activity.knowsCosts, unit = knowsCosts ? choices.unit : .tokens
        NavigationSplitView {
            SidebarView(model: model, navigator: navigator, groups: SourceGroup.grouping(sources))
                .navigationSplitViewColumnWidth(min: 232, ideal: 248, max: 320).background(SidebarInsideWindow())
        } detail: {
            Group {
                if inSettings {
                    SettingsView(model: model)
                } else if let shown {
                    SourceDetailView(model: model, source: shown, now: now, unit: unit).id(shown.id)
                } else {
                    OverviewView(model: model, sources: sources, now: now, unit: unit)
                }
            }
            .navigationTitle(inSettings ? t("Settings") : (shown.map { [$0.title, $0.nickname].compactMap { $0 }.joined(separator: " ") } ?? t("Overview")))
            .toolbar {
                if !inSettings {
                    if knowsCosts, !sources.isEmpty, shown.map({ TokenLogs.engineIDs[DisplaySourceID.provider(of: $0.familyID)] != nil }) ?? true {
                        ToolbarItem(placement: .primaryAction) {
                            Picker(t("Show tokens or cost"), selection: $choices.unit) { Text(t("Tokens")).tag(UsageUnit.tokens); Text(t("Cost")).tag(UsageUnit.cost) }
                                .pickerStyle(.segmented).fixedSize().help(t("Show tokens or cost"))
                        }
                    }
                    ToolbarItem(placement: .primaryAction) { refresh(shown) }
                }
            }
        }
        .frame(minWidth: 840, minHeight: 580)
        // Countdowns move on even while no new figures arrive, as long as anyone can see them.
        .onReceive(Timer.publish(every: 30, tolerance: 5, on: .main, in: .common).autoconnect()) { _ in moveOn() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)) { _ in moveOn() }
    }
    private func moveOn() { if SnapshotController.showsMainWindow { tick += 1 } }
    private func refresh(_ source: SourcePresentation?) -> some View {
        let busy = source == nil ? model.refreshing : model.refreshing && (model.refreshingSourceID ?? source?.id) == source?.id
        return Button {
            if let source { model.refresh(source.id) } else { Task { await model.refreshAll() } }
        } label: {
            if busy { ProgressView().controlSize(.small) } else { Label(t("Refresh"), systemImage: "arrow.clockwise") }
        }.disabled(model.refreshing || model.switchingAccountID != nil).help(t(source == nil ? "Refresh All" : "Refresh"))
    }
}

/// Keeps the window's width when the sidebar comes back. Without this the system makes the window wider by the sidebar
/// whenever its button is clicked again before it is gone.
private struct SidebarInsideWindow: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Finder() }
    func updateNSView(_ view: NSView, context: Context) { }
    private final class Finder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // The columns are put together after what they hold.
            if window != nil { DispatchQueue.main.async { [weak self] in self?.settle() } }
        }
        private func settle() {
            var view: NSView? = self
            while let next = view, !(next is NSSplitView) { view = next.superview }
            for item in ((view as? NSSplitView)?.delegate as? NSSplitViewController)?.splitViewItems ?? [] { item.collapseBehavior = .useConstraints }
        }
    }
}

private struct SidebarView: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject var navigator: AppNavigator
    @ObservedObject private var updater = AppUpdater.shared
    let groups: [SourceGroup]
    private var t: WindowText { WindowText(language: model.preferences.language) }
    private var busy: Bool { model.signingIn || model.switchingAccountID != nil }
    private var listSelection: Binding<AppNavigator.Destination?> {
        Binding(
            get: { navigator.destination.isSettings ? nil : navigator.destination },
            set: { if let next = $0 { navigator.destination = next } }
        )
    }
    var body: some View {
        // Clicking the empty part of the list must not leave the window without a page.
        List(selection: listSelection) {
            Label(t("Overview"), systemImage: "square.grid.2x2").listItemTint(.monochrome).frame(height: 24).listRowSeparator(.hidden).tag(AppNavigator.Destination.overview)
            if !groups.isEmpty {
                Section {
                    headings.frame(height: 20).listRowSeparator(.hidden)
                    ForEach(SourceRow.rows(groups), id: \.self) { row in
                        Group {
                        switch row {
                        // Room between services, so that the accounts of one read as belonging together.
                        case .gap: Color.clear.frame(height: 12).listRowInsets(EdgeInsets()).selectionDisabled().moveDisabled(true).accessibilityHidden(true)
                        case .heading(let id): heading(groups.first { $0.id == id })
                        case .source(let id):
                            if let group = groups.first(where: { $0.sources.contains { $0.id == id } }), let source = group.sources.first(where: { $0.id == id }) {
                                self.source(source, in: group).tag(AppNavigator.Destination.source(id))
                            }
                        }
                        }.listRowSeparator(.hidden)
                    }.onMove { move($0, to: $1) }.moveDisabled(busy)
                }
            }
        }
        // The sidebar style makes every row at least 32 points high, which is too much room between two services.
        .listStyle(.inset).scrollContentBackground(.hidden).environment(\.defaultMinListRowHeight, 12)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                Divider().opacity(0.6)
                HStack(spacing: 6) {
                    Button { navigator.addService() } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                            Text(t("Add Service"))
                        }
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .contentShape(Rectangle())
                    }
                    .disabled(model.switchingAccountID != nil)
                    Spacer(minLength: 4)
                    Button { navigator.showSettings(updater.hasAvailableUpdate ? .about : nil) } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "gearshape")
                            Text(t("Settings"))
                        }
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 7).padding(.vertical, 4)
                        .foregroundStyle(navigator.destination.isSettings ? QuotaClockColors.accent : .secondary)
                        .background(navigator.destination.isSettings ? QuotaClockColors.accentSelectedBackground : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 6))
                        .overlay(alignment: .topTrailing) {
                            if updater.hasAvailableUpdate {
                                Circle().fill(Color.red).frame(width: 6, height: 6).offset(x: 2, y: -2)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .help(t("Settings")).accessibilityLabel(t("Settings"))
                }
                .buttonStyle(.plain).font(.system(size: 12)).padding(.horizontal, 12).padding(.vertical, 10)
            }
        }
    }
    /// A row rather than the section's header, whose margins differ from those of the rows below.
    private var headings: some View {
        HStack(spacing: SidebarFigures.spacing) {
            Text(t("Sources")).font(.system(size: 11, weight: .semibold)).frame(maxWidth: .infinity, alignment: .leading)
            // Balances have no windows, so a list of only balances needs no column headings.
            if groups.contains(where: { $0.sources.contains { $0.rowColumns != nil } }) {
                ForEach(["5H", "WEEKLY"], id: \.self) { key in
                    Text(t(key)).font(.system(size: 10, weight: .medium)).minimumScaleFactor(0.7)
                        .frame(width: SidebarFigures.width, alignment: .trailing).accessibilityHidden(true)
                }
            }
        }.lineLimit(1).foregroundStyle(.secondary).selectionDisabled().accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
    private func move(_ offsets: IndexSet, to destination: Int) {
        model.reorderConnections(SourceRow.order(groups, moving: offsets, to: destination))
    }
    /// The same moves without dragging: one step past the neighbouring service or account.
    private func step(_ id: String, by offset: Int) {
        guard let group = groups.firstIndex(where: { $0.sources.contains { $0.id == id } }) else { return }
        var next = groups
        if groups[group].sources.count > 1, let place = groups[group].sources.firstIndex(where: { $0.id == id }), groups[group].sources.indices.contains(place + offset) {
            next[group].sources.swapAt(place, place + offset)
        } else if groups.indices.contains(group + offset) { next.swapAt(group, group + offset) }
        model.reorderConnections(next.flatMap(\.sources).map(\.id))
    }
    @ViewBuilder private func heading(_ group: SourceGroup?) -> some View {
        if let group {
            HStack(spacing: 8) { ServiceMark(familyID: group.id).frame(width: 16); Text(group.title).font(.system(size: 14, design: .serif)) }.frame(height: 20)
                .selectionDisabled().accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
        }
    }
    private func source(_ source: SourcePresentation, in group: SourceGroup) -> some View {
        HStack(spacing: 8) {
            SourceLeading(source: source, grouped: group.sources.count > 1)
            SourceTitle(source: source, label: source.accountLabel ?? source.rowFamily, grouped: group.sources.count > 1)
                .help(source.logins.map { t("Signed in with this account: %@", $0) } ?? "")
            Spacer(minLength: 4)
            SidebarFigures(source: source, paused: !model.enabled(source.id), text: t)
        }
        .accessibilityElement(children: .combine)
        .contextMenu {
            Button(t("Refresh")) { model.refresh(source.id) }.disabled(model.refreshing || !model.enabled(source.id) || source.isRememberedLogin)
            Button(t("Feature")) { model.featureSource(source.id) }.disabled(model.snapshot?.hero?.id == source.id)
            Divider()
            Button(t("Move Up")) { step(source.id, by: -1) }.disabled(busy)
            Button(t("Move Down")) { step(source.id, by: 1) }.disabled(busy)
            if source.isRememberedLogin { Divider(); Button(t("Forget This Account")) { model.forgetLogin(source.id) } }
        }
    }
}

/// What is left of the 5-hour and the weekly window, or the balance; a symbol while there is nothing to read.
private struct SidebarFigures: View {
    static let width: CGFloat = 34, spacing: CGFloat = 8
    let source: SourcePresentation
    let paused: Bool
    let text: WindowText
    @Environment(\.colorScheme) private var scheme
    /// Increased only on a selected row that is filled with the accent colour, not on the grey one of an inactive window.
    @Environment(\.backgroundProminence) private var prominence
    private func ink(_ color: Color?) -> Color { prominence == .increased ? .white : color ?? .secondary }
    var body: some View {
        if paused { symbol("pause.circle", "Paused", nil) }
        else if case .signInRequired = source.status { symbol("person.crop.circle.badge.exclamationmark", "Sign In Required", nil) }
        else {
            Group {
                if let columns = source.rowColumns {
                    HStack(spacing: Self.spacing) { figure(columns.fiveHour); figure(columns.weekly) }
                } else {
                    Text(source.headline ?? "—").foregroundStyle(ink(source.primary?.tone.color(scheme)))
                        .help(source.primary.map { text.window($0, of: source) } ?? text(source.headlineLabel))
                }
            }.font(.system(size: 12, design: .serif)).monospacedDigit().lineLimit(1).fixedSize().opacity(source.isStale ? 0.6 : 1)
        }
    }
    @ViewBuilder private func figure(_ window: QuotaWindowPresentation?) -> some View {
        if let window {
            VStack(alignment: .trailing, spacing: 2) {
                Text(QuotaFormat.percentage(window.remaining)).foregroundStyle(ink(window.tone.color(scheme)))
                QuotaBar(remaining: window.remaining, tint: ink(window.tone.color(scheme)), height: 2.5, track: ink(.primary).opacity(prominence == .increased ? 0.3 : 0.12))
            }.frame(width: Self.width)
                .help(text.window(window, of: source)).accessibilityLabel(text.window(window, of: source) + " " + QuotaFormat.percentage(window.remaining))
        } else { Color.clear.frame(width: Self.width, height: 1) }
    }
    private func symbol(_ name: String, _ label: String, _ color: Color?) -> some View {
        Image(systemName: name).foregroundStyle(ink(color)).help(text(label)).accessibilityLabel(text(label))
    }
}
