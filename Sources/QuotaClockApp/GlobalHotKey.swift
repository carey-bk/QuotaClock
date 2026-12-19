import AppKit
import Carbon.HIToolbox
import SwiftUI
import QuotaCore

/// Opens the panel from any app. Carbon hot keys need no accessibility permission.
@MainActor final class GlobalHotKey: ObservableObject {
    static let shared = GlobalHotKey()
    private static let storageKey = "menu.shortcut.v1"
    @Published private(set) var shortcut: GlobalShortcut?
    /// Why the last recorded combination is not in effect.
    @Published private(set) var problem: String?
    var action: () -> Void = {}
    /// Off while the menu bar item is hidden or a new combination is being recorded.
    var isActive = false { didSet { if isActive != oldValue { apply() } } }
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?

    private init() {
        shortcut = UserDefaults.standard.data(forKey: Self.storageKey).flatMap { try? JSONDecoder().decode(GlobalShortcut.self, from: $0) }
    }
    /// Keeps the previous combination when the new one is not available.
    func record(_ next: GlobalShortcut) {
        guard !Self.isSystemShortcut(next) else { problem = "macOS already uses this shortcut. Choose another."; return }
        let previous = shortcut
        shortcut = next
        guard register() else {
            shortcut = previous
            if isActive { _ = register() }
            problem = "Another app already uses this shortcut. Choose another."
            return
        }
        problem = nil
        if !isActive { unregister() }
        UserDefaults.standard.set(try? JSONEncoder().encode(next), forKey: Self.storageKey)
    }
    func reject() { problem = "Use at least two modifier keys, such as ⌃⌥, or a function key." }
    func clear() {
        shortcut = nil; problem = nil; unregister()
        UserDefaults.standard.removeObject(forKey: Self.storageKey)
    }
    private func apply() {
        guard isActive, shortcut != nil else { unregister(); return }
        if !register() {
            problem = "Another app already uses this shortcut. Choose another."
        }
    }
    private func register() -> Bool {
        unregister()
        guard let shortcut else { return false }
        if handler == nil {
            var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetEventDispatcherTarget(), { _, _, _ in
                MainActor.assumeIsolated { GlobalHotKey.shared.action() }
                return noErr
            }, 1, &event, nil, &handler)
        }
        let id = EventHotKeyID(signature: OSType(0x51434C4B), id: 1)
        return RegisterEventHotKey(UInt32(shortcut.keyCode), shortcut.carbonModifiers, id, GetEventDispatcherTarget(),
                                   OptionBits(kEventHotKeyExclusive), &reference) == noErr
    }
    private func unregister() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
    }
    /// Shortcuts set in System Settings win over registered ones without reporting a conflict.
    private static func isSystemShortcut(_ shortcut: GlobalShortcut) -> Bool {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr, let keys = list?.takeRetainedValue() as? [[String: Any]] else { return false }
        return keys.contains {
            $0[kHISymbolicHotKeyEnabled] as? Bool == true && $0[kHISymbolicHotKeyCode] as? Int == shortcut.keyCode &&
            ($0[kHISymbolicHotKeyModifiers] as? Int).map { UInt32($0) & UInt32(cmdKey | shiftKey | optionKey | controlKey) } == shortcut.carbonModifiers
        }
    }
}

extension GlobalShortcut {
    var carbonModifiers: UInt32 {
        UInt32((modifiers.contains(.command) ? cmdKey : 0) | (modifiers.contains(.option) ? optionKey : 0) |
               (modifiers.contains(.control) ? controlKey : 0) | (modifiers.contains(.shift) ? shiftKey : 0))
    }
    init?(_ event: NSEvent) {
        var modifiers = Modifiers()
        if event.modifierFlags.contains(.control) { modifiers.insert(.control) }
        if event.modifierFlags.contains(.option) { modifiers.insert(.option) }
        if event.modifierFlags.contains(.shift) { modifiers.insert(.shift) }
        if event.modifierFlags.contains(.command) { modifiers.insert(.command) }
        self.init(keyCode: Int(event.keyCode), modifiers: modifiers, characters: event.characters(byApplyingModifiers: []))
    }
}

/// Click, then press the combination. Escape cancels.
struct GlobalShortcutRecorder: View {
    @ObservedObject private var hotKey = GlobalHotKey.shared
    let language: AppLanguage
    var preview = false
    @State private var monitor: Any?
    @State private var wasActiveBeforeRecording = false
    private func t(_ key: String) -> String { AppText.value(key, language) }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabeledContent {
                HStack(spacing: 8) {
                    Button(monitor != nil ? t("Press a shortcut…") : hotKey.shortcut?.label ?? t("Record Shortcut")) { monitor == nil ? start() : stop() }
                        .accessibilityLabel(t("Open panel with"))
                        .accessibilityValue(monitor != nil ? t("Press a shortcut…") : hotKey.shortcut?.label ?? "")
                    if hotKey.shortcut != nil, monitor == nil {
                        Button { hotKey.clear() } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                            .buttonStyle(.plain).help(t("Remove")).accessibilityLabel(t("Remove"))
                    }
                }
            } label: { InfoLabel(title: t("Open panel with"), info: t("In the panel: arrow keys select and open rows, ⌘R refreshes, Esc closes.")) }
            if let problem = hotKey.problem { Text(t(problem)).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }.disabled(preview).onDisappear(perform: stop)
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }
    private func start() {
        // The current combination must reach the recorder instead of opening the panel.
        wasActiveBeforeRecording = hotKey.isActive
        hotKey.isActive = false
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { event in
            if event.type == .leftMouseDown { stop(); return event }
            if event.keyCode == 53 { stop(); return nil }
            if let shortcut = GlobalShortcut(event) { hotKey.record(shortcut); stop() } else { hotKey.reject() }
            return nil
        }
    }
    private func stop() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor); self.monitor = nil
        if wasActiveBeforeRecording { hotKey.isActive = true }
    }
}
