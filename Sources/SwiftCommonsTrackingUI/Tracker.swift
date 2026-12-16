import SwiftCommonsTracking
import SwiftUI

/// A value-scoped event emitter read from the SwiftUI environment.
public struct Tracker: Sendable {
    let scope: TrackingScope?
    let sink: (any TrackingSink)?
    let ledger: ExposureLedger?
    let policy: ExposurePolicy
    let paused: Bool

    /// Creates a no-op tracker until a screen and sink are installed.
    public init() {
        self.init(scope: nil, sink: nil, ledger: nil, policy: .default, paused: false)
    }

    init(
        scope: TrackingScope?, sink: (any TrackingSink)?, ledger: ExposureLedger?,
        policy: ExposurePolicy, paused: Bool
    ) {
        self.scope = scope
        self.sink = sink
        self.ledger = ledger
        self.policy = policy
        self.paused = paused
    }

    /// Returns a child tracker with an additional container.
    public func container(
        _ id: some RawRepresentable<String>, position: Int? = nil,
        attributes: [String: TrackingValue] = [:]
    ) -> Tracker {
        Tracker(
            scope: scope?.container(id, position: position, attributes: attributes),
            sink: sink, ledger: ledger, policy: policy, paused: paused)
    }

    /// Captures a component using this tracker's scope.
    public func component(
        _ id: some RawRepresentable<String>, position: Int? = nil,
        attributes: [String: TrackingValue] = [:]
    ) -> TrackedElement {
        (scope ?? TrackingScope(screen: MissingScreen.value))
            .component(id, position: position, attributes: attributes)
    }

    /// Emits one tap if the element is valid and a sink is installed.
    public func tapped(_ element: TrackedElement) {
        guard element.isValid else { return }
        sink?.record(.tapped(element))
    }

    private enum MissingScreen: String {
        case value = ""
    }
}

private struct TrackerKey: EnvironmentKey {
    static let defaultValue = Tracker()
}

private struct TrackingClockKey: EnvironmentKey {
    static let defaultValue: any Clock<Duration> = ContinuousClock()
}

private struct TrackingScreenFrameKey: EnvironmentKey {
    static let defaultValue: CGRect? = nil
}

extension EnvironmentValues {
    /// The current scoped tracker.
    public var tracker: Tracker {
        get { self[TrackerKey.self] }
        set { self[TrackerKey.self] = newValue }
    }

    /// The clock used for exposure dwell. Override it to test time deterministically.
    public var trackingClock: any Clock<Duration> {
        get { self[TrackingClockKey.self] }
        set { self[TrackingClockKey.self] = newValue }
    }

    var trackingScreenFrame: CGRect? {
        get { self[TrackingScreenFrameKey.self] }
        set { self[TrackingScreenFrameKey.self] = newValue }
    }
}
