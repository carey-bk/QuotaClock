import AppKit
import SwiftUI
import UserNotifications
import QuotaCore

/// All user notifications. Codex resets keep their original switch and detector;
/// everything else goes through `QuotaAlertDetector`.
@MainActor final class QuotaNotifications: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = QuotaNotifications()
    /// Codex resets.
    @Published private(set) var enabled: Bool
    @Published private(set) var alerts: QuotaAlertSettings
    @Published private(set) var authorized = false
    @Published private(set) var requesting = false
    @Published private(set) var permissionDenied = false
    @Published private(set) var failed = false
    private var detector: CodexResetDetector
    private var alertDetector: QuotaAlertDetector
    private let defaults = UserDefaults.standard
    private let stateKey = "codex.resetNotificationState.v1"
    private let alertsKey = "quota.alerts.v1", alertStateKey = "quota.alertState.v1"
    private var generation = 0
    private var alertGeneration = 0
    private override init() {
        enabled = UserDefaults.standard.bool(forKey: "codex.resetNotifications.enabled")
        detector = UserDefaults.standard.data(forKey: "codex.resetNotificationState.v1")
            .flatMap { try? JSONDecoder().decode(CodexResetDetector.self, from: $0) } ?? CodexResetDetector()
        alerts = UserDefaults.standard.data(forKey: "quota.alerts.v1")
            .flatMap { try? JSONDecoder().decode(QuotaAlertSettings.self, from: $0) } ?? QuotaAlertSettings()
        alertDetector = UserDefaults.standard.data(forKey: "quota.alertState.v1")
            .flatMap { try? JSONDecoder().decode(QuotaAlertDetector.self, from: $0) } ?? QuotaAlertDetector()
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
        authorized = true
        #else
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorized = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        permissionDenied = settings.authorizationStatus == .denied
        #endif
    }
    func setEnabled(_ value: Bool) {
        generation += 1
        enabled = value
        defaults.set(value, forKey: "codex.resetNotifications.enabled")
        detector = CodexResetDetector() // No retroactive notifications when enabling.
        defaults.removeObject(forKey: stateKey)
        failed = false
        if value { Task { await requestPermission() } }
    }
    var anyEnabled: Bool { enabled || alerts.anyEnabled }
    func updateAlerts(_ change: (inout QuotaAlertSettings) -> Void) {
        var next = alerts; change(&next)
        guard next != alerts else { return }
        alertGeneration += 1
        let turnedOn = next.anyEnabled && !alerts.anyEnabled
        alerts = next
        if let data = try? JSONEncoder().encode(next) { defaults.set(data, forKey: alertsKey) }
        if turnedOn || !next.anyEnabled {
            // Tracking pauses while everything is off, so old state must not be compared later.
            alertDetector = QuotaAlertDetector(); defaults.removeObject(forKey: alertStateKey)
        }
        if turnedOn { Task { await requestPermission() } }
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
        consumeAlerts(snapshot, language: language)
        guard enabled else { return }
        let events = detector.consume(snapshot)
        if let data = try? JSONEncoder().encode(detector) { defaults.set(data, forKey: stateKey) }
        let epoch = generation
        for event in events where !alerts.mutedSources.contains(event.accountID) {
            let name = snapshot.providers.first { $0.id == event.accountID }?.account?.signature ?? "Codex"
            let content = UNMutableNotificationContent()
            content.title = AppText.value(event.weekly ? "Codex weekly limit reset" : "Codex 5-hour limit reset", language)
            content.body = String(format: AppText.value("%@ · A new quota window has started.", language), name)
            content.sound = .default
            content.threadIdentifier = event.accountID; content.userInfo = ["sourceID": event.accountID]
            Task {
                await refreshPermission()
                guard enabled, generation == epoch, authorized else { return }
                do { try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: event.identifier, content: content, trigger: nil)) }
                catch { failed = true }
            }
        }
    }
    private func consumeAlerts(_ snapshot: QuotaSnapshot, language: AppLanguage) {
        guard alerts.anyEnabled else { return }
        let events = alertDetector.consume(snapshot, settings: alerts)
        if let data = try? JSONEncoder().encode(alertDetector) { defaults.set(data, forKey: alertStateKey) }
        guard !events.isEmpty else { return }
        let epoch = alertGeneration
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
            guard authorized, alertGeneration == epoch, alerts.anyEnabled else { return }
            for (event, content) in requests {
                guard alertGeneration == epoch, !alerts.mutedSources.contains(event.sourceID), isKindEnabled(event.kind) else { continue }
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

struct QuotaNotificationSettings: View {
    let language: AppLanguage
    var preview = false
    var body: some View {
        if preview {
            Text(AppText.value("Notify when Codex limits reset", language))
        } else { QuotaNotificationControls(language: language) }
    }
}
private struct QuotaNotificationControls: View {
    let language: AppLanguage
    @ObservedObject private var notifications = QuotaNotifications.shared
    @Environment(\.scenePhase) private var scenePhase
    private func t(_ key: String) -> String { AppText.value(key, language) }
    private func alert<Value>(_ path: WritableKeyPath<QuotaAlertSettings, Value>) -> Binding<Value> {
        Binding(get: { notifications.alerts[keyPath: path] }, set: { value in notifications.updateAlerts { $0[keyPath: path] = value } })
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(t("Notify when a quota runs low"), isOn: alert(\.low))
            if notifications.alerts.low {
                Stepper(String(format: t("Below %@"), QuotaFormat.percentage(notifications.alerts.lowThreshold)),
                        value: alert(\.lowThreshold), in: 5...90, step: 5).padding(.leading, 20)
            }
            Toggle(t("Notify when a quota will run out before it resets"), isOn: alert(\.runsOutEarly))
            Toggle(t("Notify when a balance runs low"), isOn: alert(\.lowBalance))
            if notifications.alerts.lowBalance {
                Stepper(String(format: t("Below %@"), notifications.alerts.balanceThreshold.formatted(.number.precision(.fractionLength(0)))),
                        value: alert(\.balanceThreshold), in: 1...500, step: 1).padding(.leading, 20)
            }
            Toggle(t("Notify when other services reset"), isOn: alert(\.reset))
            Text(t("Each window alerts once per cycle, while QuotaClock is running."))
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            Toggle(t("Notify when Codex limits reset"), isOn: Binding(get: { notifications.enabled }, set: notifications.setEnabled))
                .disabled(notifications.requesting)
            Text(t("Alerts for 5-hour and weekly resets detected while QuotaClock is running."))
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if notifications.anyEnabled && !notifications.authorized {
                if notifications.permissionDenied {
                    Text(t("Notifications are disabled in System Settings.")).font(.caption)
                    Button(t("Open Notification Settings")) {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(url) }
                    }
                } else {
                    Button(t("Allow Notifications…")) { Task { await notifications.requestPermission() } }
                        .disabled(notifications.requesting)
                }
            }
            if notifications.failed { Text(t("Notification request failed. Please try again.")).font(.caption).foregroundStyle(.secondary) }
        }
        .task { await notifications.refreshPermission() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await notifications.refreshPermission() } }
        }
    }
}
