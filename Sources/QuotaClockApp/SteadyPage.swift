import SwiftUI
import QuotaCore

/// Tells a page how wide it is, and holds that while the sidebar slides: see `SteadyWidth`.
struct SteadyPage<Page: View>: View {
    @ViewBuilder let page: (CGFloat) -> Page
    @State private var width = SteadyPages.last
    @State private var ruler = Ruler()
    var body: some View {
        Color.clear
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { ruler.measure($0) { width = $0 } }
            // The page keeps its own width, so the room around it can change without laying it out again.
            .overlay(alignment: .topLeading) { if let width { page(width - ThinScrollers.taken).frame(width: width) } }
    }

    @MainActor private final class Ruler {
        private var steady = SteadyWidth(width: SteadyPages.last)
        private var room: CGFloat = 0
        private var end: Task<Void, Never>?
        func measure(_ room: CGFloat, _ change: @escaping (CGFloat) -> Void) {
            self.room = room
            let window = SteadyPages.window, moving = steady.target
            steady.measure(room, window: window?.frame.width ?? 0, followed: window.map { $0.inLiveResize || Self.drags(room, in: $0) } ?? true)
            tell(change)
            guard let target = steady.target, target != moving else { return }
            // A movement that ends elsewhere, or not at all, must not leave the page with a wrong width.
            end?.cancel()
            end = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(600))
                guard let self, !Task.isCancelled, steady.target != nil else { return }
                steady.settle(self.room, window: SteadyPages.window?.frame.width ?? 0); tell(change)
            }
        }
        /// Whether the divider is being dragged. Whether a button of the mouse is down would not tell: that may be the next click on the sidebar's button.
        private static func drags(_ room: CGFloat, in window: NSWindow) -> Bool {
            guard let event = NSApp.currentEvent, event.type == .leftMouseDragged, event.window === window else { return false }
            return abs(event.locationInWindow.x - (window.frame.width - room)) < 24
        }
        private func tell(_ change: (CGFloat) -> Void) {
            guard let width = steady.width, width != SteadyPages.last || !told else { return }
            told = true; SteadyPages.last = width; change(width)
        }
        private var told = false
    }
}
@MainActor enum SteadyPages {
    /// Every page has the same room, so the next one starts with it.
    fileprivate(set) static var last: CGFloat?
    static var window: NSWindow? { NSApp.windows.first { $0.isVisible && $0.identifier?.rawValue.hasPrefix(AppNavigator.mainWindow) == true } }
}
