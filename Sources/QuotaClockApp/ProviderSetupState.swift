import Foundation
import QuotaCore

/// Shared with the login controller, so a browser round trip can finish after the view that began it is gone.
struct ProviderSetupState {
    /// The source whose connection just succeeded.
    private(set) var completedSourceID: String?

    mutating func beginConnection() { completedSourceID = nil }

    /// The new display order. An added account joins the end of its service's accounts; a new service comes last.
    /// Renewing a login keeps the order.
    mutating func connected(_ sourceID: String, isNew: Bool, order: [String]) -> [String] {
        completedSourceID = sourceID
        guard isNew else { return order }
        var next = order.filter { $0 != sourceID }
        let service = DisplaySourceID.provider(of: sourceID)
        let place = next.lastIndex { DisplaySourceID.provider(of: $0) == service }.map { $0 + 1 } ?? next.count
        next.insert(sourceID, at: place)
        return next
    }
}
