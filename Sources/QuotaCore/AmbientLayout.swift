import Foundation

public enum AmbientOrientation: String, Equatable, Sendable { case landscape, portrait }
/// One other source gets a large card, two get medium cards, more become rows of one list.
public enum AmbientRailDensity: String, Equatable, Sendable { case hidden, medium, square, list }

/// Coordinates use a top-left origin. Every saver instance calculates its own layout from bounds.
public struct AmbientRect: Equatable, Sendable {
    public var x: Double, y: Double, width: Double, height: Double
    public init(_ x: Double, _ y: Double, _ width: Double, _ height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }
}
public struct AmbientLayout: Equatable, Sendable {
    public var orientation: AmbientOrientation
    public var preview: Bool
    public var clock: AmbientRect
    public var hero: AmbientRect
    public var rail: AmbientRect?
    public var railDensity: AmbientRailDensity
    public var itemsPerPage: Int
    public var pageCount: Int
}
public enum AmbientLayoutEngine {
    /// Landscape hero height as a share of the display, on every display size.
    public static let heroHeightShare = 0.82
    public static let maximumRows = 8
    /// Height of a list with this many rows, as a share of its width. The same at every size, so rows never crowd.
    public static func listRatio(_ rows: Int) -> Double { (40 + Double(rows) * 41) / 360 }
    public static func layout(width: Double, height: Double, providerCount: Int, preview: Bool = false) -> AmbientLayout {
        let w = max(1, width), h = max(1, height)
        let portrait = h > w * 1.15
        let isPreview = preview || (w < 480 && h < 360)
        // Margins and gaps scale with the display. Fixed caps left large and
        // high-resolution displays with a small composition in the middle.
        let inset = isPreview ? max(10, min(w, h) * 0.045) : max(24, min(w, h) * 0.055)
        let gap = isPreview ? 10.0 : max(18, min(w, h) * 0.025)
        let contentW = max(1, w - 2 * inset)
        let x = (w - contentW) / 2
        let clockH = isPreview ? 0 : (portrait ? contentW * 0.28 : min(42, max(28, h * 0.055)))
        let top = inset + clockH + (clockH == 0 ? 0 : gap)
        let contentH = max(1, h - top - inset)
        let heroOnly = isPreview
        let clock = AmbientRect(x, inset, contentW, clockH)
        if heroOnly {
            let heroW = isPreview ? contentW : min(contentW, contentH)
            let heroH = isPreview ? contentH : heroW
            return AmbientLayout(orientation: portrait ? .portrait : .landscape, preview: isPreview,
                clock: clock, hero: AmbientRect((w - heroW) / 2, top + (contentH - heroH) / 2, heroW, heroH), rail: nil,
                railDensity: .hidden, itemsPerPage: 0, pageCount: 0)
        }
        let count = min(maximumRows, max(0, providerCount - 1)), list = count > 2
        let density: AmbientRailDensity = count == 0 ? .hidden : list ? .list : count == 1 || portrait ? .square : .medium
        let shown = density == .square ? 1 : count, pages = count == 0 ? 0 : 1
        if portrait {
            // The list is as wide as the card above it, a single further card is smaller.
            let ratio = list ? listRatio(count) : 0.62
            let heroW = max(1, min(contentW, (contentH - gap) / (1 + ratio)))
            let railW = list ? heroW : heroW * 0.62
            return AmbientLayout(orientation: .portrait, preview: false, clock: clock,
                hero: AmbientRect((w - heroW) / 2, top, heroW, heroW),
                rail: AmbientRect((w - railW) / 2, top + heroW + gap, railW, heroW * ratio),
                railDensity: density, itemsPerPage: shown, pageCount: pages)
        }
        // Rows need more width than cards to be read from the same distance.
        let share = list ? 0.72 : 0.58
        let heroW = max(1, min(h * heroHeightShare, (contentW - gap) / (1 + share)))
        let railW = max(1, min(heroW * share, contentW - heroW - gap))
        let groupX = (w - heroW - gap - railW) / 2
        let heroY = (h - heroW) / 2
        let railH = list ? min(heroW * 0.72, railW * listRatio(count)) : count == 1 ? railW : min(heroW * 0.64, 2 * railW / 360 * 170 + 12)
        let railY = heroY + heroW - railH
        return AmbientLayout(orientation: .landscape, preview: false,
            clock: AmbientRect(groupX + heroW + gap, heroY, railW, max(1, railY - heroY - gap)),
            hero: AmbientRect(groupX, heroY, heroW, heroW),
            rail: AmbientRect(groupX + heroW + gap, railY, railW, railH),
            railDensity: density, itemsPerPage: shown, pageCount: pages)
    }
    /// Eight-point maximum drift; stable within each four-minute period.
    public static func burnInOffset(at date: Date, enabled: Bool) -> (x: Double, y: Double) {
        guard enabled else { return (0, 0) }
        let step = floor(date.timeIntervalSince1970 / 240)
        return (sin(step * 1.7) * 8, cos(step * 1.3) * 8)
    }
}
