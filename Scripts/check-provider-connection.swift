import Foundation
import QuotaCore

/// Exercises the state shared by the add-service dialog, onboarding and the login controller.
/// All account IDs and preferences are fixtures; no browser or credentials are used.
@main struct CheckProviderConnection {
    static func main() throws {
        let hanz = "codex.account.hanz", alice = "codex.account.alice", vanilla = "codex.account.vanilla"
        let previous = [hanz, alice, "deepseek", "kimi"]
        var state = ProviderSetupState()
        state.beginConnection()
        precondition(state.completedSourceID == nil)

        // The store appends a new account at the very end; it must join the other accounts of its service.
        let loaded = previous + [vanilla]
        let ordered = state.connected(vanilla, isNew: true, order: loaded)
        precondition(ordered == [hanz, alice, vanilla, "deepseek", "kimi"] && state.completedSourceID == vanilla)

        var preferences = PlatformPreferences()
        preferences.connectionOrder = previous
        preferences.surfaces = SurfaceConfiguration(menu: [hanz, "deepseek"], hero: "codex", secondary: [alice])
        let original = preferences
        preferences.reorderConnections(ordered, available: loaded)
        precondition(preferences.connectionOrder == ordered)
        precondition(preferences.surfaces == original.surfaces && preferences.menuOrder == original.menuOrder && preferences.saverOrder == original.saverOrder)
        let roundTrip = try JSONDecoder().decode(PlatformPreferences.self, from: JSONEncoder().encode(preferences))
        precondition(roundTrip.connectionOrder == ordered)

        // Signing in again reports success without moving the account.
        state.beginConnection()
        precondition(state.completedSourceID == nil)
        precondition(state.connected(alice, isNew: false, order: ordered) == ordered && state.completedSourceID == alice)

        // The first account of a service comes after everything that is already connected.
        state.beginConnection()
        precondition(state.connected(hanz, isNew: true, order: ["deepseek", hanz]) == ["deepseek", hanz])
        precondition(state.connected(hanz, isNew: true, order: [hanz, "deepseek"]) == ["deepseek", hanz])
        precondition(state.connected(hanz, isNew: true, order: []) == [hanz])
        print("Provider connection checks passed: completion, placement next to the same service, persisted order and re-login.")
    }
}
