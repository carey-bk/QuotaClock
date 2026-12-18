import Foundation

/// A system-wide key combination, stored with the symbol of the key as it was typed.
public struct GlobalShortcut: Codable, Equatable, Sendable {
    public struct Modifiers: OptionSet, Codable, Equatable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let control = Modifiers(rawValue: 1), option = Modifiers(rawValue: 2)
        public static let shift = Modifiers(rawValue: 4), command = Modifiers(rawValue: 8)
    }
    public let keyCode: Int
    public let modifiers: Modifiers
    public let key: String

    /// Nil when the combination would get in the way of ordinary typing or of every app's own
    /// shortcuts: other than function keys, it needs two modifiers and one of them is not Shift.
    public init?(keyCode: Int, modifiers: Modifiers, characters: String?) {
        let function = Self.functionKeys[keyCode]
        let count = [Modifiers.control, .option, .shift, .command].filter(modifiers.contains).count
        guard function != nil || count >= 2 else { return nil }
        let typed = characters?.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)).uppercased()
        guard let key = function ?? Self.namedKeys[keyCode] ?? typed.flatMap({ $0.count == 1 ? $0 : nil }) else { return nil }
        self.keyCode = keyCode; self.modifiers = modifiers; self.key = key
    }
    /// Modifiers in the order macOS shows them.
    public var label: String {
        (modifiers.contains(.control) ? "⌃" : "") + (modifiers.contains(.option) ? "⌥" : "") +
        (modifiers.contains(.shift) ? "⇧" : "") + (modifiers.contains(.command) ? "⌘" : "") + key
    }
    private static let functionKeys = [122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20"]
    private static let namedKeys = [49: "Space", 36: "↩", 48: "⇥", 123: "←", 124: "→", 125: "↓", 126: "↑",
        115: "↖", 119: "↘", 116: "⇞", 121: "⇟"]
}
