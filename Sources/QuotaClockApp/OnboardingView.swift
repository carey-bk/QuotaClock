import SwiftUI
import QuotaCore
import CoreText

private enum WelcomeStyle {
    // Load the bundled face directly, independent of fonts installed on the Mac.
    // Both Chinese greetings use the same two glyphs: 你好.
    static let chineseGreeting: Font = {
        guard let url = Bundle.main.url(forResource: "SourceHanSansCN-Regular", withExtension: "otf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let descriptor = descriptors.first else {
            return .system(size: 62, weight: .regular)
        }
        return Font(CTFontCreateWithFontDescriptor(descriptor, 62, nil))
    }()
    static let gold = QuotaClockColors.accent
    static let silver = Color(red: 0.69, green: 0.73, blue: 0.78)
    static let buttonInk = Color(red: 0.17, green: 0.15, blue: 0.11)
}

struct OnboardingView: View {
    @ObservedObject var model: SnapshotController
    @ObservedObject var flow: OnboardingController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    /// Services with a login on this Mac.
    @State private var found: [String]?
    @State private var laterHovered = false
    @AccessibilityFocusState private var titleFocused: Bool
    private var language: AppLanguage { model.preferences.language }
    private var step: OnboardingStep { flow.progress.step }
    private var reduced: Bool { reduceMotion || (model.onboardingPreview && model.previewReduceMotion) }
    private func t(_ key: String) -> String { AppText.value(key, language) }
    private var titles: [String] { ["Your AI limits, at a glance.", "Connect your services.", "Keep your limits in sight."] }
    private var descriptions: [String] { [
        "See account limits and balances in your menu bar, widgets and screen saver.",
        "QuotaClock reads the logins already on this Mac and leaves them as they are. Other services take a sign-in or an API key.",
        "Choose a few everyday preferences. Changes are saved immediately and can be changed in Settings."
    ] }
    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 640
            VStack(spacing: 0) {
                brand.padding(.bottom, compact ? 20 : 30)
                HStack(alignment: .center, spacing: 28) {
                    fitting(introduction).frame(width: 300, alignment: .leading)
                        .frame(maxHeight: .infinity, alignment: .topLeading).padding(.top, 42)
                    fitting(page).frame(maxWidth: 408).frame(maxWidth: .infinity)
                }
                .id(step)
                .transition(reduced ? .opacity : .asymmetric(
                    insertion: .offset(x: flow.movingForward ? 30 : -30).combined(with: .opacity),
                    removal: .offset(x: flow.movingForward ? -20 : 20).combined(with: .opacity)))
                .allowsHitTesting(!flow.transitioning)
                .accessibilityHidden(flow.transitioning)
                .frame(maxHeight: .infinity)
                footer.padding(.top, compact ? 16 : 24)
            }
            .padding(.horizontal, 32)
            .padding(.top, 46)
            .padding(.bottom, 26)
            .frame(width: geometry.size.width, height: geometry.size.height)
            .background(background)
        }
        .frame(minWidth: 820, idealWidth: 820, minHeight: 568, idealHeight: 568)
        .navigationTitle("")
        .toolbarBackground(.hidden, for: .windowToolbar)
        .ignoresSafeArea(.container, edges: .top)
        .tint(WelcomeStyle.gold)
        .toggleStyle(SettingsSwitchStyle())
        .onChange(of: step) { _, _ in
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(reduced ? 140 : 420))
                titleFocused = true
            }
        }
    }
    /// Content taller than the window scrolls on its own, so the brand and the buttons below always stay in view.
    private func fitting(_ content: some View) -> some View {
        ViewThatFits(in: .vertical) { content; ScrollView { content } }
    }
    private var background: some View {
        GeometryReader { g in
            let positions: [UnitPoint] = [.init(x: 0.95, y: 0.8), .init(x: 0.8, y: 0.18), .init(x: 0.2, y: 0.8)]
            ZStack {
                Color(nsColor: .windowBackgroundColor)
                RadialGradient(colors: [WelcomeStyle.gold.opacity(scheme == .dark ? 0.14 : 0.17), .clear],
                    center: positions[step.position], startRadius: 0, endRadius: g.size.width * 0.78)
                RadialGradient(colors: [WelcomeStyle.silver.opacity(scheme == .dark ? 0.13 : 0.22), .clear],
                    center: .topLeading, startRadius: 0, endRadius: g.size.width * 0.8)
            }.animation(reduced ? nil : .easeInOut(duration: 1.2), value: step)
        }.ignoresSafeArea()
    }
    private var brand: some View {
        HStack(spacing: 10) {
            AppLogoView(style: model.platform.appLogo, size: 30)
                .accessibilityHidden(true)
            BrandWordmark(size: 19)
            Spacer()
        }.frame(height: 34)
    }
    private var introduction: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(t(titles[step.position])).font(.system(size: 32, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader).accessibilityFocused($titleFocused)
            Text(t(descriptions[step.position])).font(.system(size: 14)).lineSpacing(4)
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if step == .welcome {
                LanguageSelectionRows(model: model)
                AppearanceSelection(model: model, compact: true)
            } else if step == .display {
                Text(t("Add a QuotaClock widget from your desktop. Choose QuotaClock in macOS Screen Saver settings."))
                    .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
    @ViewBuilder private var page: some View {
        switch step {
        case .welcome: welcome
        case .connection: connection
        case .display: display
        }
    }
    private var welcome: some View {
        VStack(spacing: 18) {
            WelcomeGreeting(language: language, reducedMotion: reduced)
            AppLogoView(style: model.platform.appLogo, size: 128)
                .frame(width: 128, height: 128).accessibilityLabel("QuotaClock")
            OnboardingSurfacesView(language: language)
            Text(t("One view of your accounts. No invented quota."))
                .font(.system(size: 13)).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 8)
    }
    /// The logins of this Mac first, then whatever else is connected.
    private var services: [ServiceEntry] {
        var ids = (found ?? []) + model.connectedSources.map { DisplaySourceID.provider(of: $0) }
        ids = ids.enumerated().filter { ids.firstIndex(of: $0.element) == $0.offset }.map(\.element)
        return ids.map { ServiceEntry($0, model: model) }
    }
    private var connection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if services.isEmpty, found != nil {
                Text(t("No login found on this Mac. Add a service with a sign-in or an API key.")).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Divider()
            }
            ForEach(services) { item in
                ServiceRow(entry: item) {
                    if item.connected { standing(item.id) }
                    else { Button(t("Connect")) { model.accountFeedback = nil; AppNavigator.shared.addService(AddServiceView.first(for: item.id, model)) }.accessibilityLabel(t("Connect") + " " + item.name) }
                }.frame(minHeight: 28).accessibilityElement(children: item.connected ? .combine : .contain)
                Divider()
            }
            Button(t("Add Service") + "…") { AppNavigator.shared.addService() }
        }.padding(24).background(panel)
            .task { await look() }
            // Someone may have signed in to one of the apps meanwhile.
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await look() } }
    }
    private func look() async {
        #if ONBOARDING_PREVIEW
        found = CommandLine.arguments.contains("--no-logins") ? [] : LocalLogins.order
        #else
        let logins = await Task.detached { LocalLogins.found() }.value
        found = LocalLogins.order.filter(logins.contains)
        #endif
    }
    /// Connected says that figures came in, not only that the connection is stored.
    @ViewBuilder private func standing(_ id: String) -> some View {
        let live = model.snapshot?.providers.contains { DisplaySourceID.provider(of: $0.id) == id && model.enabled($0.id) && OnboardingReadiness.usable($0) } ?? false
        if live { ServiceRow<EmptyView>.connected(t("Connected")) }
        else { Text(t("Waiting for quota data")).font(.system(size: 11)).foregroundStyle(.secondary) }
    }
    private var display: some View {
        VStack(alignment: .leading, spacing: 14) {
            Toggle(t("Show QuotaClock in Menu Bar"), isOn: model.binding(platform: \.showMenuBar))
            if model.platform.showMenuBar { GlobalShortcutRecorder(language: language, preview: model.onboardingPreview) }
            Divider()
            QuotaNotificationSettings(language: language)
        }.font(.system(size: 14)).labeledContentStyle(GuideRowStyle()).padding(24).background(panel)
    }
    private var panel: some View {
        RoundedRectangle(cornerRadius: 18).fill(Color(nsColor: .controlBackgroundColor).opacity(scheme == .dark ? 0.65 : 0.73))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.primary.opacity(0.07)))
    }
    private var footer: some View {
        HStack(alignment: .center, spacing: 18) {
            Button { flow.move(-1, reducedMotion: reduced) } label: {
                Image(systemName: "chevron.left").frame(width: 28, height: 28)
            }.buttonStyle(.plain).accessibilityLabel(t("Back"))
                .disabled(step == .welcome || flow.transitioning)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 6) {
                    ForEach(OnboardingStep.allCases, id: \.self) { item in
                        Capsule().fill(item == step ? WelcomeStyle.gold : item.position < step.position ? WelcomeStyle.gold.opacity(0.4) : Color.primary.opacity(0.12))
                            .frame(width: item == step ? 46 : 26, height: 7)
                    }
                }.animation(reduced ? nil : .spring(response: 0.48, dampingFraction: 0.86), value: step)
                    .accessibilityHidden(true)
                Text(String(format: t("Step %d of %d"), step.position + 1, OnboardingStep.allCases.count))
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 18)
            if step != .display {
                Button(t("Set up later")) { flow.deferSetup() }
                    .buttonStyle(.plain).foregroundStyle(laterHovered ? WelcomeStyle.gold : .secondary)
                    .underline(laterHovered).onHover { laterHovered = $0 }
                    .help(t("Leave the guide now. Resume it from General settings."))
                    .disabled(flow.transitioning)
            }
            Button {
                if step == .display { flow.finish() }
                else { flow.move(1, reducedMotion: reduced) }
            } label: {
                Text(t(step == .display ? "Open QuotaClock" : "Continue"))
                    .font(.system(size: 14, weight: .semibold)).padding(.horizontal, 22).frame(height: 42)
                    .foregroundStyle(WelcomeStyle.buttonInk)
                    .background(LinearGradient(colors: [Color(red: 0.89, green: 0.83, blue: 0.68), Color(red: 0.80, green: 0.71, blue: 0.53)], startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                    .contentShape(Capsule())
            }.buttonStyle(.plain).keyboardShortcut(.defaultAction).disabled(flow.transitioning)
        }.frame(height: 48)
    }
}

/// Outside a form a labelled control would stand right behind its label instead of below the switches.
private struct GuideRowStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 12) { configuration.label; Spacer(minLength: 0); configuration.content } }
}

private struct WelcomeGreeting: View {
    let language: AppLanguage
    let reducedMotion: Bool
    @State private var displayedLanguage: AppLanguage?

    // Separate the two Chinese variants so identical greetings never appear consecutively.
    private let languages: [AppLanguage] = [.english, .chinese, .japanese, .traditionalChinese, .korean, .french]
    private var current: AppLanguage { displayedLanguage ?? language }
    private var font: Font {
        switch current {
        case .chinese, .traditionalChinese: WelcomeStyle.chineseGreeting
        default: .system(size: 62, weight: .light, design: .serif)
        }
    }

    var body: some View {
        ZStack {
            Text(AppText.value("Hello", current))
                .font(font)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .id(current)
                .transition(.opacity)
        }
        // Keep the logo and captions stationary as glyph metrics change.
        .frame(maxWidth: .infinity)
        .frame(height: 86)
        .animation(reducedMotion ? nil : .easeInOut(duration: 0.4), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppText.value("Hello", language))
        .task(id: language) {
            displayedLanguage = language
            var index = languages.firstIndex(of: language) ?? 0
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(2)) }
                catch { return }
                guard !Task.isCancelled else { return }
                index = (index + 1) % languages.count
                displayedLanguage = languages[index]
            }
        }
    }
}
