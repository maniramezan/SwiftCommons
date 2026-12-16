import SwiftCommonsTracking
import SwiftUI

/// The visibility signal used to measure exposure.
public enum ExposureSource: Sendable, Hashable {
    /// Area visibility intersected with the screen and enclosing scroll viewports.
    case scrollVisibility
    /// Presence in the view hierarchy, for content outside a scroll view.
    case presence
}

extension View {
    /// Installs a sink for tracking descendants.
    public func trackingSink(_ sink: any TrackingSink) -> some View {
        modifier(TrackingSinkModifier(sink: sink))
    }

    /// Starts a fresh screen scope and an exposure ledger for each appearance.
    public func trackingScreen(
        _ id: some RawRepresentable<String>, exposurePaused: Bool = false,
        policy: ExposurePolicy = .default
    ) -> some View {
        modifier(
            TrackingScreenModifier(
                scope: TrackingScope(screen: id), paused: exposurePaused, policy: policy))
    }

    /// Enters a container and optionally measures its own exposure.
    ///
    /// Omit `identity` to measure a single container at this location per appearance.
    public func trackingContainer(
        _ id: some RawRepresentable<String>, position: Int? = nil,
        attributes: [String: TrackingValue] = [:], tracksExposure: Bool = false,
        identity: AnyHashable? = nil
    ) -> some View {
        modifier(
            TrackingContainerModifier(
                id: id.rawValue, position: position, attributes: attributes,
                tracksExposure: tracksExposure, identity: identity))
    }

    /// Measures continuous exposure for a captured element and stable identity.
    public func trackingExposure(
        _ element: TrackedElement, identity: AnyHashable,
        source: ExposureSource = .scrollVisibility, isEnabled: Bool = true
    ) -> some View {
        modifier(
            ExposureModifier(
                element: element, identity: identity, source: source, isEnabled: isEnabled))
    }
}

private struct TrackingSinkModifier: ViewModifier {
    @Environment(\.tracker) private var tracker
    let sink: any TrackingSink

    func body(content: Content) -> some View {
        content.environment(
            \.tracker,
            Tracker(
                scope: tracker.scope, sink: sink, ledger: tracker.ledger,
                policy: tracker.policy, paused: tracker.paused))
    }
}

private struct TrackingScreenModifier: ViewModifier {
    @Environment(\.tracker) private var tracker
    @State private var ledger = ExposureLedger()
    @State private var screenFrame: CGRect?
    let scope: TrackingScope
    let paused: Bool
    let policy: ExposurePolicy

    func body(content: Content) -> some View {
        content
            .environment(
                \.tracker,
                Tracker(
                    scope: scope, sink: tracker.sink, ledger: ledger,
                    policy: policy, paused: paused)
            )
            .environment(\.trackingScreenFrame, screenFrame)
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                screenFrame = frame
            }
            .onAppear { ledger.reset() }
    }
}

private struct TrackingContainerModifier: ViewModifier {
    @Environment(\.tracker) private var tracker
    let id: String
    let position: Int?
    let attributes: [String: TrackingValue]
    let tracksExposure: Bool
    let identity: AnyHashable?

    func body(content: Content) -> some View {
        let child = tracker.container(
            Identifier(rawValue: id), position: position, attributes: attributes)
        content
            .modifier(
                OptionalContainerExposure(
                    element: tracksExposure ? child.scope?.containerElement : nil,
                    identity: identity ?? AnyHashable(ContainerIdentity.singleton))
            )
            .environment(\.tracker, child)
    }
}

private struct OptionalContainerExposure: ViewModifier {
    let element: TrackedElement?
    let identity: AnyHashable?

    func body(content: Content) -> some View {
        if let element, let identity {
            content.trackingExposure(element, identity: identity)
        } else {
            content
        }
    }
}

private enum ContainerIdentity: Hashable {
    case singleton
}

private struct Identifier: RawRepresentable {
    let rawValue: String
}
