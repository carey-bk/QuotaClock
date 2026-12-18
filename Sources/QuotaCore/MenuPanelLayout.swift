import CoreGraphics
import Foundation

/// Fixed sizes of the menu panel's pieces. Heights are computed, never measured,
/// so expanding a row can animate without a layout pass in between.
public enum MenuPanelMetrics {
    public static let width = 360.0
    /// Content plus a small margin on both sides.
    public static let outerWidth = 372.0
    public static let margin = 4.0
    public static let spacing = 12.0
    public static let cardHeight = 170.0
    public static let detailedHeight = 360.0
    public static let headingsHeight = 22.0
    public static let groupHeight = 30.0
    public static let rowHeight = 46.0
    public static let actionsHeight = 34.0
    public static let confirmHeight = 70.0
    /// Above and below an expanded row or a confirmation.
    public static let insetGap = 4.0
    public static let listPadding = 6.0
    public static let footerHeight = 34.0
    /// Shown instead of everything else when there is no source to list.
    public static let emptyHeight = 230.0
    static let minimumList = 120.0
}

/// How tall each part is for the current content and state, within the height the screen offers.
public struct MenuPanelLayout: Equatable, Sendable {
    /// The large featured card, when the screen has room for it above a usable list.
    public let detailed: Bool
    public let listContent: Double
    public let listViewport: Double
    public let height: Double
    public var listScrolls: Bool { listContent > listViewport + 0.5 }

    public init(content: MenuPanelContent, navigation: MenuPanelNavigation = .init(), detailed wantsDetailed: Bool, available: Double) {
        typealias M = MenuPanelMetrics
        guard content.featured != nil else {
            detailed = false; listContent = 0; listViewport = 0; height = M.emptyHeight + M.margin * 2
            return
        }
        let list = Self.listHeight(content, navigation: navigation)
        let fixed = M.margin * 2 + M.footerHeight + M.spacing + (list > 0 ? M.spacing : 0)
        let smallestList = min(list, M.minimumList)
        detailed = wantsDetailed && available >= fixed + M.detailedHeight + smallestList
        let featured = detailed ? M.detailedHeight : M.cardHeight
        listContent = list
        listViewport = min(list, max(smallestList, available - fixed - featured))
        height = fixed + featured + listViewport
    }
    public static func listHeight(_ content: MenuPanelContent, navigation: MenuPanelNavigation = .init()) -> Double {
        typealias M = MenuPanelMetrics
        guard !content.rows.isEmpty else { return 0 }
        return content.rows.reduce(M.listPadding * 2 + (content.showsColumns ? M.headingsHeight : 0)) { total, row in
            guard let source = row.source else { return total + M.groupHeight }
            if source.id == navigation.confirmingID { return total + M.confirmHeight + M.insetGap * 2 }
            if source.id == navigation.expandedID { return total + M.cardHeight + M.actionsHeight + M.insetGap * 2 }
            return total + M.rowHeight
        }
    }
    /// The panel window spans everything below the menu bar. Its empty part is transparent and
    /// passes clicks through, so growing content never has to resize a window.
    public static func frame(anchor: CGRect, screen: CGRect, alignment: MenuBarAlignment) -> CGRect {
        let height = max(220, anchor.minY - screen.minY - 10)
        let x = alignment.origin(anchorMin: anchor.minX, anchorMax: anchor.maxX, width: MenuPanelMetrics.outerWidth,
                                 screenMin: screen.minX, screenMax: screen.maxX)
        return CGRect(x: x, y: anchor.minY - 6 - height, width: MenuPanelMetrics.outerWidth, height: height)
    }
}
