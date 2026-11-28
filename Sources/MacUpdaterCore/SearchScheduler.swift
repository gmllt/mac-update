import Foundation

/// Bounded fan-out for independent searches. Running searches finish before a stop;
/// no more work is scheduled once stop is requested. Results are delivered serially.
public enum SearchScheduler {
    @MainActor
    public static func run<Input: Sendable, Output: Sendable>(
        _ inputs: [Input], maxConcurrent: Int = 4,
        operation: @escaping @Sendable (Input) async -> Output,
        shouldStop: () -> Bool = { false },
        receive: (Output) -> Void
    ) async {
        let limit = max(1, maxConcurrent)
        var next = 0
        await withTaskGroup(of: Output.self) { group in
            func enqueue() {
                guard next < inputs.count, !shouldStop(), !Task.isCancelled else { return }
                let input = inputs[next]
                next += 1
                group.addTask { await operation(input) }
            }
            for _ in 0..<min(limit, inputs.count) { enqueue() }
            while let result = await group.next() {
                receive(result)
                enqueue()
            }
        }
    }
}

public struct SearchOutcome: Sendable {
    public let manager: Manager
    public let started: Date
    public let result: ScanResult?
    public let error: String?
    public let errorCode: Int
    public init(manager: Manager, started: Date, result: ScanResult? = nil, error: String? = nil, errorCode: Int = 0) {
        self.manager = manager; self.started = started; self.result = result
        self.error = error; self.errorCode = errorCode
    }
}
