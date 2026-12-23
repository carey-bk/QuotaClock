import SwiftUI
import QuotaCore

/// What the panel reports besides quota figures.
struct MenuPanelStatus {
    var refreshing = false
    var refreshingSourceID: String?
    var retryReason: String?
    var retryDate: Date?
    var hasConfiguredProviders = true
    var hasAvailableUpdate = false
    /// Sources that may be switched to right now.
    var switchableIDs: Set<String> = []
    /// Of those, the ones that must sign in again first.
    var signInIDs: Set<String> = []
    var switchingSourceID: String?
    var switchingStage: String?
    var feedback: String?
}
struct MenuPanelActions {
    var toggle: (String) -> Void = { _ in }
    var refreshAll: () -> Void = {}
    var refresh: (String) -> Void = { _ in }
    var details: (String) -> Void = { _ in }
    var feature: (String) -> Void = { _ in }
    var requestSwitch: (String) -> Void = { _ in }
    var cancelSwitch: () -> Void = {}
    var confirmSwitch: (String) -> Void = { _ in }
    var openMain: () -> Void = {}
    var settings: () -> Void = {}
    var quit: () -> Void = {}
}

/// Featured card, one list of every other source, and the toolbar.
/// Presentation only: previews pass fixtures and no actions.
struct MenuPanelView: View {
    let snapshot: QuotaSnapshot?
    let language: AppLanguage
    var navigation = MenuPanelNavigation()
    var status = MenuPanelStatus()
    var actions = MenuPanelActions()
    var detailedFeature = false
    var presentationID = 0
    var forceReducedMotion = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = 0
    private var reduced: Bool { reduceMotion || forceReducedMotion }
    private var motion: Animation? { reduced ? nil : .timingCurve(0.22, 0.8, 0.25, 1, duration: 0.32) }
    private func t(_ key: String) -> String { AppText.value(key, language) }
    /// Display order also holds the placeholder shown when the current Codex login is unknown.
    private func provider(_ id: String?) -> ProviderQuota? { snapshot?.providersInDisplayOrder.first { $0.id == id } }

    var body: some View {
        GeometryReader { area in
            let content = MenuPanelContent(snapshot: snapshot)
            let layout = MenuPanelLayout(content: content, navigation: navigation, detailed: detailedFeature, available: area.size.height)
            Group {
                if let featured = provider(content.featured?.id) {
                    VStack(spacing: MenuPanelMetrics.spacing) {
                        ProviderCard(provider: featured, density: layout.detailed ? .full : .medium, language: language, usesSystemTint: true)
                            .frame(width: MenuPanelMetrics.width, height: layout.detailed ? MenuPanelMetrics.detailedHeight : MenuPanelMetrics.cardHeight)
                            .modifier(Reveal(shown: revealed > 0, reduced: reduced))
                        if !content.rows.isEmpty { list(content, layout: layout).modifier(Reveal(shown: revealed > 1, reduced: reduced)) }
                        toolbar(content).modifier(Reveal(shown: revealed > 2, reduced: reduced))
                    }.padding(MenuPanelMetrics.margin)
                } else { emptyState }
            }
            .frame(width: MenuPanelMetrics.outerWidth)
            // WindowServer ignores fully transparent pixels. One alpha step under the content keeps
            // the gaps between cards clickable, while the empty space below passes clicks through.
            .background(Color.black.opacity(1.0 / 255.0))
            .animation(motion, value: navigation)
            .animation(motion, value: layout)
        }
        .foregroundStyle(.primary)
        .environment(\.locale, Locale(identifier: language.localeIdentifier))
        .task(id: presentationID) {
            revealed = reduced ? 3 : 0
            guard !reduced else { return }
            // Every opening starts a fresh, cancellable top-to-bottom reveal.
            for level in 1...3 {
                do { try await Task.sleep(for: .milliseconds(level == 1 ? 20 : 65)) } catch { return }
                withAnimation(motion) { revealed = level }
            }
        }
    }
    private struct Reveal: ViewModifier {
        let shown: Bool, reduced: Bool
        func body(content: Content) -> some View { content.opacity(shown ? 1 : 0).offset(y: reduced || shown ? 0 : -9) }
    }

    // MARK: List

    private static let fade: CGFloat = 24

    private func list(_ content: MenuPanelContent, layout: MenuPanelLayout) -> some View {
        let shape = RoundedRectangle(cornerRadius: ProviderCardTokens.radius, style: .continuous)
        return ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 0) {
                    if content.showsColumns { columnHeadings }
                    ForEach(content.rows) { row in
                        switch row {
                        case .group(let id, let title, let count): group(id, title, count)
                        case .source(let source, let grouped): sourceRow(source, grouped: grouped)
                        }
                    }
                }.padding(MenuPanelMetrics.listPadding)
            }
            .scrollDisabled(!layout.listScrolls).scrollIndicators(.never)
            // Keyboard scrolling stops above the fade, so the selected row is never half hidden.
            .safeAreaPadding(.bottom, layout.listScrolls ? Self.fade : 0)
            .onChange(of: navigation) { _, next in
                guard layout.listScrolls, let id = next.confirmingID ?? next.expandedID ?? next.selectedID else { return }
                withAnimation(motion) { scroll.scrollTo(id) }
            }
        }
        .frame(width: MenuPanelMetrics.width, height: layout.listViewport)
        .mask(alignment: .bottom) {
            VStack(spacing: 0) {
                Rectangle()
                if layout.listScrolls { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: Self.fade) }
            }
        }
        .clipShape(shape)
        .background(GlassCardBackground())
    }
    private var columnHeadings: some View {
        HStack(spacing: MenuSourceRow.cellSpacing) {
            Spacer()
            ForEach(["5H", "WEEKLY"], id: \.self) { key in
                HStack(spacing: 4) {
                    Text(t(key)); Spacer(minLength: 0); Text(t("RESETS")).fontWeight(.regular)
                }.lineLimit(1).minimumScaleFactor(0.7).frame(width: MenuSourceRow.cellWidth)
            }
        }.font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            .padding(.trailing, MenuSourceRow.trailingInset).frame(height: MenuPanelMetrics.headingsHeight).accessibilityHidden(true)
    }
    private func group(_ id: String, _ title: String, _ count: Int) -> some View {
        HStack(spacing: 8) {
            ServiceMark(familyID: id).frame(width: 16)
            Text(title).font(.system(size: 14, design: .serif))
            Text(String(format: t("%d accounts"), count)).font(.system(size: 10)).foregroundStyle(.secondary)
            Spacer()
        }.padding(.horizontal, 10).frame(height: MenuPanelMetrics.groupHeight)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
    @ViewBuilder private func sourceRow(_ source: SourcePresentation, grouped: Bool) -> some View {
        if source.id == navigation.confirmingID { confirmation(source).transition(.opacity) }
        else if source.id == navigation.expandedID { expanded(source).transition(.opacity) }
        else {
            MenuSourceRow(source: source, grouped: grouped, selected: source.id == navigation.selectedID,
                          switchable: status.switchableIDs.contains(source.id),
                          progress: source.id == status.switchingSourceID ? status.switchingStage ?? "Checking account…" : nil,
                          language: language, open: { actions.toggle(source.id) }, switchAccount: { actions.requestSwitch(source.id) })
                .transition(.opacity)
        }
    }
    private func expanded(_ source: SourcePresentation) -> some View {
        VStack(spacing: 0) {
            ProviderCard(provider: provider(source.id), density: .medium, drawsPanel: false, language: language, usesSystemTint: true)
                .frame(height: MenuPanelMetrics.cardHeight)
                .contentShape(Rectangle()).onTapGesture { actions.toggle(source.id) }
                .accessibilityAction(named: Text(t("Collapse"))) { actions.toggle(source.id) }
            HStack(spacing: 6) {
                action("Refresh", "arrow.clockwise", busy: source.id == status.refreshingSourceID) { actions.refresh(source.id) }
                action("Details", "slider.horizontal.3") { actions.details(source.id) }
                action("Feature", "star") { actions.feature(source.id) }
                if status.switchableIDs.contains(source.id) {
                    action("Switch", "arrow.left.arrow.right") { actions.requestSwitch(source.id) }
                }
            }.padding(.horizontal, 10).frame(height: MenuPanelMetrics.actionsHeight, alignment: .top)
        }
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
        .padding(.vertical, MenuPanelMetrics.insetGap)
    }
    private func action(_ title: String, _ icon: String, busy: Bool = false, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: 5) {
                if busy { ProgressView().controlSize(.mini) } else { Image(systemName: icon) }
                Text(t(title)).lineLimit(1).minimumScaleFactor(0.8)
            }.font(.system(size: 10, weight: .medium)).padding(.horizontal, 6)
                .frame(maxWidth: .infinity).frame(height: 26)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(busy)
    }
    private func confirmation(_ source: SourcePresentation) -> some View {
        let signIn = status.signInIDs.contains(source.id)
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(question(source.nickname ?? source.title)).font(.system(size: 14, design: .serif)).lineLimit(1).minimumScaleFactor(0.8)
                Text(t(signIn ? "Sign in to this account before switching to it." : "This restarts Codex and interrupts running tasks.")).font(.system(size: 10)).foregroundStyle(.secondary)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
            choice("Cancel", prominent: false, perform: actions.cancelSwitch)
            choice(signIn ? "Sign In" : "Switch", prominent: true) { actions.confirmSwitch(source.id) }
        }.padding(.horizontal, 12).frame(height: MenuPanelMetrics.confirmHeight)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
            .padding(.vertical, MenuPanelMetrics.insetGap)
    }
    /// Account names stay in italic serif wherever they appear.
    private func question(_ name: String) -> AttributedString {
        var text = AttributedString(String(format: t("Switch to %@?"), name))
        if let range = text.range(of: name) { text[range].font = .system(size: 14, design: .serif).italic() }
        return text
    }
    private func choice(_ title: String, prominent: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(t(title)).font(.system(size: 12, weight: .medium)).lineLimit(1).fixedSize().padding(.horizontal, 12).frame(height: 26)
                .foregroundStyle(prominent ? Color.white : Color.primary)
                .background(prominent ? Color(red: 0.62, green: 0.47, blue: 0.24) : Color.primary.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    // MARK: Toolbar

    private func toolbar(_ content: MenuPanelContent) -> some View {
        HStack(spacing: 6) {
            Button(action: actions.openMain) {
                statusText(content).font(.system(size: 10.5)).multilineTextAlignment(.leading).minimumScaleFactor(0.75)
                    .padding(.horizontal, 9).frame(maxWidth: .infinity, alignment: .leading).frame(height: MenuPanelMetrics.footerHeight)
                    .background(GlassCardBackground(radius: 12)).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if status.refreshing {
                ProgressView().controlSize(.small).frame(width: 34, height: MenuPanelMetrics.footerHeight)
                    .background(GlassCardBackground(radius: 12)).accessibilityLabel(t("Refreshing…"))
            } else {
                glassButton("Refresh", "arrow.clockwise", action: actions.refreshAll).disabled(status.switchingSourceID != nil)
            }
            glassButton("Details", "square.grid.2x2", action: actions.openMain)
            glassButton("Settings", "gearshape", action: actions.settings)
                .overlay(alignment: .topTrailing) { updateDot }
                .accessibilityValue(status.hasAvailableUpdate ? t("Update available") : "")
            glassButton("Quit", "power", action: actions.quit).disabled(status.switchingSourceID != nil)
        }.frame(width: MenuPanelMetrics.width)
    }
    @ViewBuilder private func statusText(_ content: MenuPanelContent) -> some View {
        let sources = [content.featured].compactMap { $0 } + content.rows.compactMap(\.source)
        let date = sources.compactMap(\.updatedAt).min() ?? snapshot?.generatedAt
        // After the switch the account becomes the featured card, so its row can no longer show progress.
        let stage = status.switchingSourceID.flatMap { id in content.sourceIDs.contains(id) ? nil : status.switchingStage }
        if let feedback = status.feedback ?? stage { Text(t(feedback)).font(.system(size: 10)).lineLimit(2) }
        else if status.refreshing { Text(t("Refreshing…")).lineLimit(1) }
        else if let reason = status.retryReason, let retry = status.retryDate {
            VStack(alignment: .leading, spacing: 1) {
                Text(t(reason)).lineLimit(1)
                HStack(spacing: 3) { Text(t("Retry")); Text(retry, style: .relative) }.font(.system(size: 9))
            }
        } else if let date {
            let text = WindowText(language: language), stale = sources.contains(where: \.isStale)
            TimelineView(.periodic(from: date, by: 60)) { context in
                let now = max(context.date, Date())
                Text(stale ? t("Stale") + " · " + text.ago(date, now: now) : text.updated(date, now: now)).monospacedDigit().lineLimit(1)
            }
        }
    }
    private func glassButton(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 13.5, weight: .medium)).frame(width: 34, height: MenuPanelMetrics.footerHeight)
                .background(GlassCardBackground(radius: 12)).contentShape(Rectangle())
        }.buttonStyle(.plain).help(t(title)).accessibilityLabel(t(title))
    }
    @ViewBuilder private var updateDot: some View {
        if status.hasAvailableUpdate {
            Circle().fill(.red).frame(width: 7, height: 7)
                .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 1))
                .padding(3).allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    // MARK: Empty

    private var emptyMessage: String {
        if !status.hasConfiguredProviders { return "No providers configured" }
        return snapshot?.providers.isEmpty != false ? "Waiting for quota data" : "No active providers."
    }
    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "slider.horizontal.3").font(.system(size: 25, weight: .light)).foregroundStyle(.secondary).accessibilityHidden(true)
            Text(t(emptyMessage)).font(.system(size: 17, weight: .semibold)).multilineTextAlignment(.center)
            Button(t(status.hasConfiguredProviders ? "Settings" : "Configure a provider"), action: actions.settings)
                .buttonStyle(.borderedProminent).overlay(alignment: .topTrailing) { updateDot }
            if let message = status.feedback { Text(t(message)).font(.caption).multilineTextAlignment(.center) }
            Button(t("Quit"), action: actions.quit).buttonStyle(.plain).foregroundStyle(.secondary)
        }.padding(24).frame(width: MenuPanelMetrics.width, height: MenuPanelMetrics.emptyHeight)
            .background(GlassCardBackground()).padding(MenuPanelMetrics.margin)
    }
}
