/// Serializes synchronous submissions to an asynchronous receiver in stream order.
///
/// Pending events drain when the sink is released. Use ``finish()`` to await delivery.
/// The receiver should keep up with submissions because the queue is unbounded.
public final class OrderedTrackingSink: TrackingSink {
    private let continuation: AsyncStream<TrackingEvent>.Continuation
    private let delivery: Task<Void, Never>

    /// Starts a single consumer that awaits each delivery before taking the next event.
    public init(deliver: @escaping @Sendable (TrackingEvent) async -> Void) {
        let (stream, continuation) = AsyncStream.makeStream(of: TrackingEvent.self)
        self.continuation = continuation
        delivery = Task {
            for await event in stream {
                await deliver(event)
            }
        }
    }

    /// Enqueues an event unless the sink has finished.
    public func record(_ event: TrackingEvent) {
        continuation.yield(event)
    }

    /// Stops accepting events and waits for previously submitted events to drain.
    public func finish() async {
        continuation.finish()
        await delivery.value
    }

    deinit {
        continuation.finish()
    }
}
