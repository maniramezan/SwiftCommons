import SwiftCommonsTracking
import Synchronization

/// A thread-safe tracking sink that keeps every event in memory for assertions.
///
///     let sink = RecordingTrackingSink()
///     let view = CatalogView().trackingSink(sink)
///     // ... host the view and advance its tracking clock ...
///     #expect(sink.viewed.map(\.component) == ["item_card"])
public final class RecordingTrackingSink: TrackingSink {
    private let recorded = Mutex<[TrackingEvent]>([])

    /// Creates an empty sink.
    public init() {}

    /// Every recorded event, in arrival order.
    public var events: [TrackingEvent] {
        recorded.withLock { $0 }
    }

    /// The elements of the recorded views, in arrival order.
    public var viewed: [TrackedElement] {
        events.compactMap { event in
            guard case .viewed(let element) = event else { return nil }
            return element
        }
    }

    /// The elements of the recorded taps, in arrival order.
    public var tapped: [TrackedElement] {
        events.compactMap { event in
            guard case .tapped(let element) = event else { return nil }
            return element
        }
    }

    /// Appends one event.
    public func record(_ event: TrackingEvent) {
        recorded.withLock { $0.append(event) }
    }

    /// Forgets every recorded event.
    public func removeAll() {
        recorded.withLock { $0.removeAll() }
    }
}
