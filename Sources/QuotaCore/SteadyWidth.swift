import Foundation

/// The width a page is laid out for. While a sidebar slides in or out, that is the width the page ends up with:
/// it is laid out once and moves along, instead of anew for every frame on the way.
public struct SteadyWidth: Equatable, Sendable {
    public private(set) var width: CGFloat?
    /// The end of a movement under way.
    public private(set) var target: CGFloat?
    private var window: CGFloat = 0
    /// What the sidebar took when it was last seen.
    private var sidebar: CGFloat?
    public init(width: CGFloat? = nil) { self.width = width }

    /// Takes in the room there is now. `followed` is a change made by hand, as with a dragged divider, which the page follows at once.
    /// Only the first change tells: a button pressed later on does not stop a sidebar that slides already.
    public mutating func measure(_ room: CGFloat, window: CGFloat, followed: Bool) {
        guard let width, self.window == window else { return settle(room, window: window) }
        if let target {
            if abs(room - target) < 1 { self.target = nil }
            return
        }
        guard !followed else { return settle(room, window: window) }
        // Movements end on halves of a point, which are not worth another layout.
        guard abs(room - width) >= 1 else { return }
        // More room comes from a sidebar that leaves, less from one that returns to a page that had the whole window.
        if room > width { move(to: window) }
        else if abs(width - window) < 1, let sidebar { move(to: window - sidebar) }
        else { settle(room, window: window) }
    }
    /// Takes the room as it is, also when a movement ended elsewhere than expected.
    public mutating func settle(_ room: CGFloat, window: CGFloat) {
        if window - room >= 1 { sidebar = window - room }
        width = room; self.window = window; target = nil
    }
    private mutating func move(to end: CGFloat) { target = end; width = end }
}
