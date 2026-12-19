import SwiftUI
import QuotaCore

@MainActor final class OnboardingController: ObservableObject {
    static let shared = OnboardingController()
    @Published private(set) var progress: OnboardingProgress
    @Published var isPresented: Bool
    @Published private(set) var transitioning = false
    @Published private(set) var movingForward = true
    private let persists: Bool
    init(persists: Bool = true, startingStep: OnboardingStep = .welcome) {
        self.persists = persists
        var saved = persists ? OnboardingProgress.load() : .init()
        if !persists { saved.move(to: startingStep) }
        progress = saved; isPresented = saved.shouldPresentAutomatically
    }
    func move(_ offset: Int, reducedMotion: Bool) {
        guard !transitioning, let next = progress.step.offset(by: offset) else { return }
        transitioning = true; movingForward = offset > 0
        withAnimation(reducedMotion ? nil : .easeInOut(duration: 0.38)) { progress.move(to: next) }
        persist()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reducedMotion ? 120 : 400))
            transitioning = false
        }
    }
    func reopen() {
        if progress.completedAt != nil { progress.move(to: .welcome) }
        isPresented = true
    }
    func finish() { progress.finish(); persist(); isPresented = false }
    func deferSetup() { progress.deferSetup(); persist(); isPresented = false }
    private func persist() { if persists { try? progress.save() } }
}

/// The welcome guide and the main window share one window, so finishing the guide leads straight to the overview.
struct QuotaClockRootView: View {
    @ObservedObject var model: SnapshotController
    @StateObject private var onboarding: OnboardingController
    init(model: SnapshotController, flow: OnboardingController? = nil) {
        self.model = model
        _onboarding = StateObject(wrappedValue: flow ?? (model.onboardingPreview ? OnboardingController(persists: false) : .shared))
    }
    var body: some View {
        Group {
            if onboarding.isPresented { OnboardingView(model: model, flow: onboarding) }
            else { MainWindowView(model: model) }
        }.background(OnboardingWindowChrome(immersive: onboarding.isPresented))
    }
}

/// The guide fills a fixed window without a title bar; leaving it restores an ordinary window.
struct OnboardingWindowChrome: NSViewRepresentable {
    let immersive: Bool
    func makeNSView(context: Context) -> ChromeView { ChromeView() }
    func updateNSView(_ view: ChromeView, context: Context) { view.immersive = immersive; view.configure() }
    final class ChromeView: NSView {
        var immersive = false
        private var applied: Bool?
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); configure() }
        func configure() {
            // Nothing to undo in a window that never showed the guide.
            guard let window, applied != immersive, immersive || applied != nil else { return }
            applied = immersive
            DispatchQueue.main.async { [weak self, weak window] in
                guard let self, let window else { return }
                let immersive = self.immersive, available = window.screen?.visibleFrame.size ?? NSSize(width: 1100, height: 750)
                window.styleMask.insert(.fullSizeContentView)
                window.titlebarAppearsTransparent = immersive
                window.titleVisibility = immersive ? .hidden : .visible
                window.titlebarSeparatorStyle = immersive ? .none : .automatic
                window.toolbar?.isVisible = !immersive
                window.isMovableByWindowBackground = immersive
                window.contentMinSize = NSSize(width: 820, height: immersive ? 600 : 560)
                window.contentMaxSize = immersive ? NSSize(width: 1600, height: 1200) : NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
                window.setContentSize(NSSize(width: min(immersive ? 820 : 980, available.width - 40), height: min(immersive ? 600 : 700, available.height - 60)))
                window.center()
            }
        }
    }
}
