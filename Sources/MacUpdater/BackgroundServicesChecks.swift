#if DEBUG
import Foundation
import MacUpdaterCore

/// Headless checks of the actual AppStore timer coordinator. No scans, notifications,
/// history writes or preference writes: the search operation is a local async fixture.
@MainActor enum BackgroundServicesChecks {
    static func run() async {
        let store = AppStore(preview: true)
        var searches = 0
        store.automaticSearchOverride = { searches += 1; return true }
        store.schedule.enabled = true
        store.nextAutomaticSearch = Date().addingTimeInterval(-3600)
        store.busy = true
        await store.automaticSearchTick()
        precondition(searches == 0, "A busy app must defer scheduled searches")
        store.busy = false; store.confirmUpdates = true
        await store.automaticSearchTick()
        precondition(searches == 0, "Update confirmation must defer scheduled searches")
        store.confirmUpdates = false; store.confirmCleanup = true
        await store.automaticSearchTick()
        precondition(searches == 0, "Cleanup confirmation must defer scheduled searches")
        store.confirmCleanup = false; store.error = "Fixture alert"
        await store.automaticSearchTick()
        precondition(searches == 0, "An alert must defer scheduled searches")
        store.error = nil
        await store.automaticSearchTick()
        precondition(searches == 1, "A missed deadline must catch up exactly once")
        precondition(store.nextAutomaticSearch! > Date(), "The next deadline must be in the future")
        await store.automaticSearchTick()
        precondition(searches == 1, "No catch-up storm")
        store.nextAutomaticSearch = Date().addingTimeInterval(-1)
        store.automaticSearchOverride = { searches += 1; return false }
        await store.automaticSearchTick()
        precondition(searches == 2 && store.automaticSearchDue, "A lock conflict must keep the search pending")
        await store.automaticSearchTick()
        precondition(searches == 2, "A lock conflict must not retry on every tick")
        store.automaticSearchOverride = { searches += 1; return true }
        await store.automaticSearchTick(now: Date().addingTimeInterval(61))
        precondition(searches == 3 && !store.automaticSearchDue, "Deferred search must resume after retry delay")
        store.schedule.enabled = false; store.nextAutomaticSearch = nil
        store.automaticSearchDue = true // launch check, independent of recurrence
        await store.automaticSearchTick()
        precondition(searches == 4 && store.nextAutomaticSearch == nil, "Launch check must work without recurrence")
        await store.automaticSearchTick()
        precondition(searches == 4 && store.searchTimer == nil, "No idle timer or duplicate launch check")
        print("Background services: busy/confirmation/alert deferral, single catch-up, lock retry and launch-only checks passed. No real operations executed.")
    }
}
#endif
