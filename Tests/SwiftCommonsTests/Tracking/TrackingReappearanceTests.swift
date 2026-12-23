import SwiftCommonsTestSupport
import SwiftCommonsTracking
import SwiftCommonsTrackingUI
import SwiftUI
import TestCommons
import TestCommonsUI
import Testing

private enum ID: String {
    case catalog
    case itemCard = "item_card"
}

/// The ways a screen can leave and return while SwiftUI keeps its state.
enum RetainingContainer: Sendable {
    case tabs
    case navigation

    /// On macOS a covered navigation root never disappears in a hosted window, so there is no
    /// second appearance to test.
    static var testable: [RetainingContainer] {
        #if os(macOS)
        [.tabs]
        #else
        [.tabs, .navigation]
        #endif
    }
}

@MainActor @Observable private final class Model {
    var coversScreen = false
    @ObservationIgnored var appearances: [UUID] = []
    @ObservationIgnored var disappearances = 0
}

private struct ItemView: View {
    @Environment(\.tracker) private var tracker

    var body: some View {
        Color.blue.frame(width: 100, height: 100)
            .trackingExposure(tracker.component(ID.itemCard), identity: 1, source: .presence)
    }
}

private struct ScreenView: View {
    @State private var stateIdentity = UUID()
    let model: Model

    var body: some View {
        ItemView()
            .trackingScreen(ID.catalog)
            .onAppear { model.appearances.append(stateIdentity) }
            .onDisappear { model.disappearances += 1 }
    }
}

private struct RootView: View {
    @Bindable var model: Model
    let container: RetainingContainer
    let sink: RecordingTrackingSink
    let clock: TestCommons.ManualClock

    var body: some View {
        Group {
            switch container {
            case .tabs:
                TabView(selection: $model.coversScreen) {
                    Tab("First", systemImage: "1.circle", value: false) {
                        ScreenView(model: model)
                    }
                    Tab("Second", systemImage: "2.circle", value: true) {
                        Text(verbatim: "Second")
                    }
                }
            case .navigation:
                NavigationStack {
                    ScreenView(model: model)
                        .navigationDestination(isPresented: $model.coversScreen) {
                            Text(verbatim: "Second")
                        }
                }
            }
        }
        .trackingSink(sink)
        .environment(\.trackingClock, clock)
        .environment(\.scenePhase, .active)
    }
}

@Suite(.serialized)
@MainActor struct TrackingReappearanceTests {
    @Test(arguments: RetainingContainer.testable)
    func retainedScreenCountsExposureAgain(container: RetainingContainer) async throws {
        let model = Model()
        let sink = RecordingTrackingSink()
        let clock = TestCommons.ManualClock()
        let hosted = HostedView.edgeToEdge(
            RootView(model: model, container: container, sink: sink, clock: clock),
            size: CGSize(width: 400, height: 400))
        defer { hosted.close() }

        try await waitUntil("first appearance dwell") { clock.sleeperCount == 1 }
        clock.advance(by: .milliseconds(500))
        try await waitUntil("first exposure") { sink.viewed.count == 1 }

        model.coversScreen = true
        try await waitUntil("screen left") { model.disappearances == 1 }
        model.coversScreen = false
        try await waitUntil("screen returned") { model.appearances.count == 2 }
        try #require(
            Set(model.appearances).count == 1, "The container must keep the screen's state")

        // A transition can restart the dwell, so keep advancing until one completes.
        try await waitUntil("second exposure") {
            clock.advance(by: .milliseconds(500))
            return sink.viewed.count == 2
        }
        #expect(sink.viewed.map(\.component) == ["item_card", "item_card"])
    }

    private func waitUntil(
        _ description: String, _ predicate: @MainActor () -> Bool
    ) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(10))
        while !predicate() && clock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }
        try #require(predicate(), "\(description)")
    }
}
