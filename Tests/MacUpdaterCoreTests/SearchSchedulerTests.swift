import Foundation
import Testing
@testable import MacUpdaterCore

private actor ConcurrencyProbe {
    var active = 0
    var peak = 0
    var started: [Int] = []
    func enter(_ value: Int) { active += 1; peak = max(peak, active); started.append(value) }
    func leave() { active -= 1 }
}
struct SearchSchedulerTests {
    @Test @MainActor func searchesOverlapWithinTheConfiguredLimit() async {
        let probe = ConcurrencyProbe()
        var results: [Int] = []
        await SearchScheduler.run(Array(0..<9), maxConcurrent: 3, operation: { value in
            await probe.enter(value)
            try? await Task.sleep(nanoseconds: 30_000_000)
            await probe.leave()
            return value
        }, receive: { results.append($0) })
        #expect(await probe.peak == 3)
        #expect(await probe.active == 0)
        #expect(results.sorted() == Array(0..<9))
    }
    @Test @MainActor func stoppingDrainsRunningSearchesWithoutStartingTheQueue() async {
        let probe = ConcurrencyProbe()
        var stop = false
        var completed = 0
        await SearchScheduler.run(Array(0..<8), maxConcurrent: 2, operation: { value in
            await probe.enter(value)
            try? await Task.sleep(nanoseconds: 20_000_000)
            await probe.leave()
            return value
        }, shouldStop: { stop }, receive: { _ in completed += 1; stop = true })
        #expect(completed == 2)
        #expect(await probe.started.sorted() == [0, 1])
        #expect(await probe.active == 0)
    }
    @Test @MainActor func failedSourceDoesNotPreventOtherResults() async {
        var failures = 0
        var successes = 0
        await SearchScheduler.run([Manager.brew, .mas, .npm], operation: { manager in
            manager == .mas
                ? SearchOutcome(manager: manager, started: Date(), error: "Fixture error", errorCode: 1)
                : SearchOutcome(manager: manager, started: Date(), result: ScanResult(items: [], detail: "OK"))
        }, receive: { outcome in
            if outcome.result == nil { failures += 1 } else { successes += 1 }
        })
        #expect(failures == 1)
        #expect(successes == 2)
    }
}
