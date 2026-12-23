import AppKit
import SwiftUI
import UserNotifications
import QuotaCore

/// All user notifications. `QuotaAlertDetector` finds what there is to tell.
@MainActor final class QuotaNotifications: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = QuotaNotifications()
    @Published private(set) var alerts: QuotaAlertSettings
    @Published private(set) var authorized = false
    @Published private(set) var requesting = false
    @Published private(set) var permissionDenied = false
    @Published private(set) var failed = false
    private var detector: QuotaAlertDetector
    /// As last written. Nil when nothing was written since the start or the last change of the switches.
    private var savedDetector: QuotaAlertDetector?
    private let defaults = UserDefaults.standard
    private let alertsKey = "quota.alerts.v1", stateKey = "quota.alertState.v1"
    private var generation = 0
    private override init() {
        alerts = UserDefaults.standard.data(forKey: "quota.alerts.v1")
            .flatMap { try? JSONDecoder().decode(QuotaAlertSettings.self, from: $0) } ?? QuotaAlertSettings()
        detector = UserDefaults.standard.data(forKey: "quota.alertState.v1")
            .flatMap { try? JSONDecoder().decode(QuotaAlertDetector.self, from: $0) } ?? QuotaAlertDetector()
        // Resets of Codex had a switch and a memory of their own up to build 176.
        for key in ["codex.resetNotifications.enabled", "codex.resetNotificationState.v1"] { UserDefaults.standard.removeObject(forKey: key) }
        super.init()
        #if !ONBOARDING_PREVIEW // Previews run without an app bundle, which the notification center requires.
        UNUserNotificationCenter.current().delegate = self
        #endif
    }
    func binding(source id: String) -> Binding<Bool> {
        Binding(get: { !self.alerts.mutedSources.contains(id) }, set: { allowed in
            self.updateAlerts { if allowed { $0.mutedSources.remove(id) } else { $0.mutedSources.insert(id) } }
        })
    }
    func refreshPermission() async {
        #if ONBOARDING_PREVIEW
        permissionDenied = CommandLine.arguments.contains("--notifications-denied"); authorized = !permissionDenied
        #else
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorized = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        permissionDenied = settings.authorizationStatus == .denied
        #endif
    }
    var anyEnabled: Bool { alerts.anyEnabled }
    func updateAlerts(_ change: (inout QuotaAlertSettings) -> Void) {
        var next = alerts; change(&next)
        guard next != alerts else { return }
        generation += 1
        let old = alerts, begins = next.anyEnabled && !old.anyEnabled
        alerts = next
        if let data = try? JSONEncoder().encode(next) { defaults.set(data, forKey: alertsKey) }
        if begins || !next.anyEnabled {
            // Tracking pauses while everything is off, so old state must not be compared later.
            detector = QuotaAlertDetector(); savedDetector = nil; defaults.removeObject(forKey: stateKey)
        }
        let more = [(old.reset, next.reset), (old.low, next.low), (old.runsOutEarly, next.runsOutEarly), (old.lowBalance, next.lowBalance)].contains { !$0 && $1 }
        if more, !authorized { Task { await requestPermission() } }
    }
    func requestPermission() async {
        guard !requesting else { return }
        requesting = true
        failed = false
        defer { requesting = false }
        do { _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
        catch { failed = true }
        await refreshPermission()
    }
    func consume(_ snapshot: QuotaSnapshot, language: AppLanguage) {
        guard alerts.anyEnabled else { return }
        let events = detector.consume(snapshot, settings: alerts)
        if savedDetector.map(detector.differs) ?? true, let data = try? JSONEncoder().encode(detector) {
            defaults.set(data, forKey: stateKey); savedDetector = detector
        }
        guard !events.isEmpty else { return }
        let epoch = generation
        let requests: [(QuotaAlertDetector.Event, UNMutableNotificationContent)] = events.compactMap { event in
            guard let provider = snapshot.providers.first(where: { $0.id == event.sourceID }) else { return nil }
            let copy = QuotaAlertCopy(event, provider: provider, language: language)
            let content = UNMutableNotificationContent()
            content.title = copy.title; content.body = copy.body; content.sound = .default
            content.threadIdentifier = event.sourceID; content.userInfo = ["sourceID": event.sourceID]
            return (event, content)
        }
        guard !requests.isEmpty else { return }
        Task {
            await refreshPermission()
            // Resets are told unasked, so the first one is where macOS gets to ask.
            if !authorized, !permissionDenied { await requestPermission() }
            guard authorized, generation == epoch, alerts.anyEnabled else { return }
            for (event, content) in requests {
                guard generation == epoch, !alerts.mutedSources.contains(event.sourceID), isKindEnabled(event.kind) else { continue }
                do { try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: event.identifier, content: content, trigger: nil)) }
                catch { failed = true }
            }
        }
    }
    private func isKindEnabled(_ kind: QuotaAlertDetector.Kind) -> Bool {
        switch kind {
        case .low: alerts.low
        case .runsOutEarly: alerts.runsOutEarly
        case .reset: alerts.reset
        case .lowBalance: alerts.lowBalance
        }
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        await MainActor.run { self.anyEnabled ? [.banner, .sound] : [] }
    }
    /// Clicking a notification shows the source it is about.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let source = response.notification.request.content.userInfo["sourceID"] as? String
        await MainActor.run { AppNavigator.shared.showMain(source.map { .source($0) }) }
    }
}

struct QuotaAlertCopy {
    let title: String
    let body: String
    init(_ event: QuotaAlertDetector.Event, provider: ProviderQuota, language: AppLanguage) {
        func t(_ key: String) -> String { AppText.value(key, language) }
        let name = [SourcePresentation.title(provider), provider.nickname].compactMap { $0 }.joined(separator: " ")
        let window = t(event.windowName)
        func time(_ date: Date) -> String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: language.localeIdentifier)
            formatter.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "MM/dd HH:mm"
            return formatter.string(from: date)
        }
        switch event.kind {
        case .low:
            title = String(format: t("%@ is running low"), name)
            let left = String(format: t("%1$@ · %2$@ remaining"), window, QuotaFormat.percentage(event.value))
            body = left + (event.date.map { " · " + t("RESET") + " " + time($0) } ?? "")
        case .runsOutEarly:
            title = String(format: t("%@ may run out early"), name)
            body = String(format: t("%1$@ · at this pace runs out around %2$@"), window, event.date.map(time) ?? "—")
        case .reset:
            title = String(format: t("%@ limit reset"), name)
            body = String(format: t("%@ · A new quota window has started."), window)
        case .lowBalance:
            title = String(format: t("%@ balance is low"), name)
            body = String(format: t("%@ left."), provider.primaryBalance.map { $0.formatted($0.total) } ?? "—")
        }
    }
}

/// The two alerts most people want, for the welcome guide. All kinds, thresholds and single sources are in Settings.
struct QuotaNotificationSettings: View {
    let language: AppLanguage
    @ObservedObject private var notifications = QuotaNotifications.shared
    @Environment(\.scenePhase) private var scenePhase
    private func t(_ key: String) -> String { AppText.value(key, language) }
    private func binding(_ path: WritableKeyPath<QuotaAlertSettings, Bool>) -> Binding<Bool> {
        Binding(get: { notifications.alerts[keyPath: path] }, set: { value in notifications.updateAlerts { $0[keyPath: path] = value } })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t("Quota alerts")).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
            Toggle(t("Service quota resets"), isOn: binding(\.reset))
            Toggle(t("Quota is low"), isOn: binding(\.low))
            if notifications.anyEnabled && !notifications.authorized { permission }
            if notifications.failed { Text(t("Notification request failed. Please try again.")).font(.system(size: 11)).foregroundStyle(.secondary) }
        }
        .task { await notifications.refreshPermission() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await notifications.refreshPermission() } }
        }
    }
    @ViewBuilder private var permission: some View {
        if notifications.permissionDenied {
            VStack(alignment: .leading, spacing: 4) {
                Text(t("Notifications are disabled in System Settings.")).font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(t("Open Notification Settings")) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(url) }
                }
            }
        } else {
            Button(t("Allow Notifications…")) { Task { await notifications.requestPermission() } }.disabled(notifications.requesting)
        }
    }
}
