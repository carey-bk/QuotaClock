import Foundation

/// Keyboard and pointer state of the menu panel, kept free of views so it can be tested.
public struct MenuPanelNavigation: Equatable, Sendable {
    public enum Key: Sendable { case up, down, expand, toggle, collapse, escape }
    public enum Outcome: Equatable, Sendable { case handled, ignored, closePanel }
    public private(set) var selectedID: String?
    /// At most one row is open at a time, either for details or for a switch confirmation.
    public private(set) var expandedID: String?
    public private(set) var confirmingID: String?
    public init() {}

    public mutating func press(_ key: Key, in ids: [String]) -> Outcome {
        retain(ids)
        switch key {
        case .up, .down:
            guard !ids.isEmpty else { return .ignored }
            guard let selectedID, let index = ids.firstIndex(of: selectedID) else {
                self.selectedID = key == .down ? ids.first : ids.last; return .handled
            }
            self.selectedID = ids[min(ids.count - 1, max(0, index + (key == .down ? 1 : -1)))]
            return .handled
        case .expand, .toggle:
            // A confirmation is only ever answered by its own buttons.
            guard let selectedID, confirmingID == nil else { return .ignored }
            expandedID = key == .toggle && expandedID == selectedID ? nil : selectedID
            return .handled
        case .collapse:
            guard closeRow() else { return .ignored }
            return .handled
        case .escape:
            return closeRow() ? .handled : .closePanel
        }
    }
    public mutating func toggle(_ id: String) {
        selectedID = id; confirmingID = nil
        expandedID = expandedID == id ? nil : id
    }
    public mutating func confirm(_ id: String) { selectedID = id; expandedID = nil; confirmingID = id }
    public mutating func cancelConfirmation() { confirmingID = nil }
    /// Sources can disappear, or move to the featured card, while the panel is open.
    public mutating func retain(_ ids: [String]) {
        if let selectedID, !ids.contains(selectedID) { self.selectedID = nil }
        if let expandedID, !ids.contains(expandedID) { self.expandedID = nil }
        if let confirmingID, !ids.contains(confirmingID) { self.confirmingID = nil }
    }
    private mutating func closeRow() -> Bool {
        guard expandedID != nil || confirmingID != nil else { return false }
        expandedID = nil; confirmingID = nil
        return true
    }
}
