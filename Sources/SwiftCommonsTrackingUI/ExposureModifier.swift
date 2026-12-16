import SwiftCommonsTracking
import SwiftUI

struct ExposureModifier: ViewModifier {
    @Environment(\.tracker) private var tracker
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.trackingClock) private var clock
    @Environment(\.trackingScreenFrame) private var screenFrame
    @State private var visible = false
    @State private var latestElement: TrackedElement?
    let element: TrackedElement
    let identity: AnyHashable
    let source: ExposureSource
    let isEnabled: Bool

    func body(content: Content) -> some View {
        let active =
            isEnabled && visible && scenePhase == .active && !tracker.paused && element.isValid
        let taskID = DwellID(
            active: active, key: ExposureKey(element: element, identity: identity),
            policy: tracker.policy, source: source)
        content
            .modifier(
                VisibilityModifier(
                    visible: $visible, source: source, threshold: tracker.policy.minVisibleFraction,
                    screenFrame: screenFrame)
            )
            .onChange(of: element, initial: true) { _, latest in
                latestElement = latest
            }
            .task(id: taskID) {
                guard active, let ledger = tracker.ledger, let sink = tracker.sink else { return }
                do {
                    try await clock.sleep(for: tracker.policy.minDuration)
                    try Task.checkCancellation()
                    if let latestElement, latestElement.isValid,
                        ExposureKey(element: latestElement, identity: identity) == taskID.key,
                        ledger.markExposed(taskID.key)
                    {
                        sink.record(.viewed(latestElement))
                    }
                } catch {
                    return
                }
            }
    }
}

private struct DwellID: Equatable {
    let active: Bool
    let key: ExposureKey
    let policy: ExposurePolicy
    let source: ExposureSource
}

private struct VisibilityModifier: ViewModifier {
    @Binding var visible: Bool
    @State private var geometryVisible = false
    @State private var scrollVisible = false
    @State private var hasScroll = false
    let source: ExposureSource
    let threshold: Double
    let screenFrame: CGRect?

    func body(content: Content) -> some View {
        switch source {
        case .scrollVisibility:
            content
                .onGeometryChange(for: VisibilitySnapshot.self) { proxy in
                    let horizontal = proxy.bounds(of: .scrollView(axis: .horizontal))
                    let vertical = proxy.bounds(of: .scrollView(axis: .vertical))
                    let hasScroll = horizontal != nil || vertical != nil
                    guard let screenFrame else {
                        return VisibilitySnapshot(visible: false, hasScroll: hasScroll)
                    }
                    let frame = proxy.frame(in: .global)
                    let local = CGRect(origin: .zero, size: proxy.size)
                    guard frame.width > 0, frame.height > 0 else {
                        return VisibilitySnapshot(visible: false, hasScroll: hasScroll)
                    }
                    let screen = screenFrame.offsetBy(dx: -frame.minX, dy: -frame.minY)
                    var intersection = local.intersection(screen)
                    if let horizontal {
                        intersection = intersection.intersection(horizontal)
                    }
                    if let vertical {
                        intersection = intersection.intersection(vertical)
                    }
                    let enough =
                        !intersection.isNull && !intersection.isEmpty
                        && intersection.width * intersection.height >= frame.width * frame.height
                            * threshold
                    return VisibilitySnapshot(visible: enough, hasScroll: hasScroll)
                } action: { snapshot in
                    geometryVisible = snapshot.visible
                    hasScroll = snapshot.hasScroll
                    visible = snapshot.visible && (!snapshot.hasScroll || scrollVisible)
                }
                .onScrollVisibilityChange(threshold: threshold) {
                    scrollVisible = $0
                    visible = geometryVisible && (!hasScroll || $0)
                }
                .onAppear { visible = geometryVisible && (!hasScroll || scrollVisible) }
                .onDisappear { visible = false }
        case .presence:
            content
                .onAppear { visible = true }
                .onDisappear { visible = false }
        }

    }
}

private struct VisibilitySnapshot: Equatable, Sendable {
    let visible: Bool
    let hasScroll: Bool
}
