import Foundation

/// What the menu panel lists: one featured source, then every other visible source grouped by service.
public struct MenuPanelContent: Equatable, Sendable {
    public enum Row: Identifiable, Equatable, Sendable {
        /// Heads a service with several listed accounts.
        case group(id: String, title: String, count: Int)
        case source(SourcePresentation, grouped: Bool)
        public var id: String {
            switch self {
            case .group(let id, _, _): "group." + id
            case .source(let source, _): source.id
            }
        }
        public var source: SourcePresentation? { if case .source(let source, _) = self { source } else { nil } }
    }
    public let featured: SourcePresentation?
    public let rows: [Row]

    public init(snapshot: QuotaSnapshot?, now: Date = Date()) {
        let visible = (snapshot?.providersInDisplayOrder ?? []).filter { snapshot?.platformPreferences?.preference($0.id).menuBarVisible ?? true }
        let sources = visible.map { SourcePresentation($0, now: now) }
        featured = sources.first
        rows = SourceGroup.grouping(Array(sources.dropFirst())).flatMap { group -> [Row] in
            guard group.sources.count > 1 else { return group.sources.map { .source($0, grouped: false) } }
            return [.group(id: group.id, title: group.title, count: group.sources.count)] + group.sources.map { .source($0, grouped: true) }
        }
    }
    /// Balances have no windows, so a list of only balances needs no column headings.
    public var showsColumns: Bool { rows.contains { !($0.source?.rowWindows.isEmpty ?? true) } }
    public var sourceIDs: [String] { rows.compactMap { $0.source?.id } }
}
