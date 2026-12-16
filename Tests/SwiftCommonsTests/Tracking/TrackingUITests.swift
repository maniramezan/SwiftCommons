#if os(macOS)
import SwiftCommonsTracking
import SwiftCommonsTrackingUI
import SwiftUI
import Synchronization
import TestCommons
import TestCommonsUI
import Testing

private enum ID: String {
    case catalog, shelf
    case itemCard = "item_card"
    case invalid = "Invalid"
}

private final class Sink: TrackingSink {
    private let storage = Mutex<[TrackingEvent]>([])
    var events: [TrackingEvent] { storage.withLock { $0 } }
    func record(_ event: TrackingEvent) { storage.withLock { $0.append(event) } }
}

@MainActor @Observable private final class Model {
    @ObservationIgnored var itemRemoved = false
    @ObservationIgnored var screenRemoved = false
    var present = true
    var screenPresent = true
    var paused = false
    var enabled = true
    var phase: ScenePhase = .active
    var identity = 1
    var replacementClockEnabled = false
    let replacementClock = TestCommons.ManualClock()
    var position = 1
    var source = ExposureSource.presence
    var container = false
    var invalid = false
    var tap = false
    var scrollFirst = true
}

private struct ItemView: View {
    @Environment(\.tracker) var tracker
    let model: Model

    var body: some View {
        let element = tracker.component(
            model.invalid ? ID.invalid : .itemCard, position: model.position,
            attributes: ["item_id": .int(model.position)])
        Color.blue.frame(width: 100, height: 100)
            .trackingExposure(
                element, identity: model.identity, source: model.source, isEnabled: model.enabled
            )
            .onChange(of: model.tap) { _, tapped in
                if tapped { tracker.tapped(element) }
            }
    }
}

private struct RootView: View {
    let model: Model
    let sink: Sink
    let clock: TestCommons.ManualClock

    var body: some View {
        Group {
            if model.screenPresent {
                ZStack {
                    Color.clear
                    if model.present {
                        if model.container {
                            Color.blue.frame(width: 100, height: 100)
                                .trackingContainer(ID.shelf, tracksExposure: true)
                        } else {
                            ItemView(model: model).trackingContainer(ID.shelf)
                                .onDisappear { model.itemRemoved = true }
                        }
                    }
                }
                .trackingScreen(ID.catalog, exposurePaused: model.paused)
                .onDisappear { model.screenRemoved = true }
            }
        }
        .trackingSink(sink)
        .environment(
            \.trackingClock,
            model.replacementClockEnabled ? model.replacementClock : clock
        )
        .environment(\.scenePhase, model.phase)
    }
}

private struct FractionRoot: View {
    let sink: Sink
    let clock: TestCommons.ManualClock

    var body: some View {
        ScrollView {
            FractionItem()
        }
        .trackingScreen(ID.catalog)
        .trackingSink(sink)
        .environment(\.trackingClock, clock)
        .environment(\.scenePhase, .active)
    }
}

private struct FractionItem: View {
    @Environment(\.tracker) var tracker

    var body: some View {
        Color.blue.frame(width: 100, height: 100)
            .trackingExposure(tracker.component(ID.itemCard), identity: 1)
    }
}

private struct NestedFractionRoot: View {
    let sink: Sink
    let clock: TestCommons.ManualClock
    let top: CGFloat

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                Color.clear.frame(height: top)
                ScrollView(.horizontal) {
                    FractionItem()
                }.frame(height: 100)
            }
        }
        .trackingScreen(ID.catalog)
        .trackingSink(sink)
        .environment(\.trackingClock, clock)
        .environment(\.scenePhase, .active)
    }
}

private struct ScrollingRoot: View {
    let model: Model
    let sink: Sink
    let clock: TestCommons.ManualClock

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    FractionItem().id(1)
                    Color.clear.frame(height: 100).id(2)
                }
            }
            .onChange(of: model.scrollFirst) { _, first in
                proxy.scrollTo(first ? 1 : 2, anchor: .top)
            }
        }
        .trackingScreen(ID.catalog)
        .trackingSink(sink)
        .environment(\.trackingClock, clock)
        .environment(\.scenePhase, .active)
    }
}

private struct SameAxisRoot: View {
    let sink: Sink
    let clock: TestCommons.ManualClock

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    Color.clear.frame(height: 80)
                    ScrollView { FractionItem() }
                        .frame(height: 100)
                }
            }
            .frame(height: 100)
            Color.clear.frame(height: 100)
        }
        .trackingScreen(ID.catalog)
        .trackingSink(sink)
        .environment(\.trackingClock, clock)
        .environment(\.scenePhase, .active)
    }
}

private struct GridRoot: View {
    let sink: Sink
    let clock: TestCommons.ManualClock

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.fixed(100))]) {
                FractionItem()
            }
        }
        .trackingScreen(ID.catalog)
        .trackingSink(sink)
        .environment(\.trackingClock, clock)
        .environment(\.scenePhase, .active)
    }
}

@Suite(.serialized)
@MainActor struct TrackingUITests {
    private func waitUntil(
        timeout: Duration = .seconds(10), _ description: String,
        _ predicate: @MainActor () -> Bool
    ) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        while !predicate() && clock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }
        try #require(predicate(), "\(description)")
    }

    @Test func dwellAndSnapshot() async throws {
        let model = Model()
        let sink = Sink()
        let clock = TestCommons.ManualClock()
        let hosted = HostedView(
            RootView(model: model, sink: sink, clock: clock),
            size: CGSize(width: 150, height: 150))
        defer { hosted.close() }
        #expect(hosted.waitForStableRender(timeout: .seconds(2), minimumFrames: 2))
        try await waitUntil("initial exposure sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(499))
        #expect(sink.events.isEmpty)
        model.position = 2
        try #require(hosted.waitForStableRender(timeout: .seconds(2), minimumFrames: 2))
        clock.advance(by: .milliseconds(1))
        try await waitUntil("first viewed event") { sink.events.count == 1 }
        guard case .viewed(let item) = try #require(sink.events.first) else {
            Issue.record("Expected a viewed event")
            return
        }
        #expect(item.position == 2)
        #expect(item.attributes["item_id"] == .int(2))
        #expect(item.containers == ["shelf"])
        model.present = false
        try await waitUntil("item removed") { model.itemRemoved }
        model.present = true
        try await waitUntil("presentation reappearance sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(500))
        try await Task.sleep(for: .milliseconds(50))
        #expect(sink.events.count == 1)
        model.screenPresent = false
        try await waitUntil("screen removed") { model.screenRemoved }
        model.screenPresent = true
        try await waitUntil("screen reappearance sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(500))
        try await waitUntil("second viewed event") { sink.events.count == 2 }
    }

    @Test func cancellationPauseBackgroundAndIdentity() async throws {
        let model = Model()
        let sink = Sink()
        let clock = TestCommons.ManualClock()
        let hosted = HostedView(
            RootView(model: model, sink: sink, clock: clock),
            size: CGSize(width: 150, height: 150))
        defer { hosted.close() }
        #expect(hosted.waitForStableRender(timeout: .seconds(2), minimumFrames: 2))
        try await waitUntil("initial cancellation sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(499))
        model.present = false
        try await waitUntil("presentation cancellation") { clock.sleeperCount == 0 }
        model.present = true
        try await waitUntil("re-enabled sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(499))
        #expect(sink.events.isEmpty)
        model.enabled = false
        try await waitUntil("disable cancellation") { clock.sleeperCount == 0 }
        clock.advance(by: .seconds(1))
        #expect(sink.events.isEmpty)
        model.enabled = true
        try await waitUntil("pause re-enabled sleeper") { clock.sleeperCount >= 1 }
        model.paused = true
        #expect(hosted.waitForStableRender(timeout: .seconds(2), minimumFrames: 2))
        try await waitUntil("pause cancellation") { clock.sleeperCount == 0 }
        model.paused = false
        try await waitUntil("background reactivation sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(499))
        model.phase = .background
        try await waitUntil("background cancellation") { clock.sleeperCount == 0 }
        model.phase = .active
        try await waitUntil("identity 1 sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(499))
        model.replacementClockEnabled = true
        #expect(hosted.waitForStableRender(timeout: .seconds(2), minimumFrames: 2))
        model.identity = 2
        try await waitUntil("replacement cancels the original dwell and starts its own") {
            clock.sleeperCount == 0 && model.replacementClock.sleeperCount == 1
        }
        clock.advance(by: .milliseconds(1))
        model.replacementClock.advance(by: .milliseconds(499))
        #expect(sink.events.isEmpty)
        model.replacementClock.advance(by: .milliseconds(1))
        try await waitUntil("identity 2 viewed event") { sink.events.count == 1 }
        model.replacementClockEnabled = false
        #expect(hosted.waitForStableRender(timeout: .seconds(2), minimumFrames: 2))
        model.identity = 1
        try await waitUntil("restored identity sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(500))
        try await waitUntil("identity 1 viewed event") { sink.events.count == 2 }
    }

    @Test func tapDoesNotImplyExposureAndInvalidIsSuppressed() async throws {
        let model = Model()
        let sink = Sink()
        let clock = TestCommons.ManualClock()
        let hosted = HostedView(
            RootView(model: model, sink: sink, clock: clock),
            size: CGSize(width: 150, height: 150))
        defer { hosted.close() }
        try await waitUntil("tap test exposure sleeper") { clock.sleeperCount >= 1 }
        model.tap = true
        try await waitUntil("invalid tap remains the only event") { sink.events.count == 1 }
        guard case .tapped(let item) = try #require(sink.events.first) else {
            Issue.record("Expected a tapped event")
            return
        }
        #expect(item.component == "item_card")
        #expect(item.containers == ["shelf"])
        model.invalid = true
        try await waitUntil("invalid identity cancellation") { clock.sleeperCount == 0 }
        model.tap = false
        try await Task.sleep(for: .milliseconds(50))
        model.tap = true
        try await Task.sleep(for: .milliseconds(100))
        clock.advance(by: .seconds(1))
        #expect(sink.events.count == 1)
    }

    @Test func containerExposureWithoutIdentity() async throws {
        let model = Model()
        model.container = true
        let sink = Sink()
        let clock = TestCommons.ManualClock()
        let hosted = HostedView(
            RootView(model: model, sink: sink, clock: clock),
            size: CGSize(width: 150, height: 150))
        defer { hosted.close() }
        try await waitUntil("container exposure sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(500))
        try await waitUntil("threshold viewed event") { sink.events.count == 1 }
        guard case .viewed(let element) = try #require(sink.events.first) else {
            Issue.record("Expected a viewed event")
            return
        }
        #expect(element.component == nil)
        #expect(element.containers == ["shelf"])
    }

    @Test func visibleFractionBoundary() async throws {
        let clock = TestCommons.ManualClock()
        let belowSink = Sink()
        let thresholdSink = Sink()
        let below = HostedView(
            FractionRoot(sink: belowSink, clock: clock),
            size: CGSize(width: 100, height: 49))
        let threshold = HostedView(
            FractionRoot(sink: thresholdSink, clock: clock),
            size: CGSize(width: 100, height: 50))
        defer {
            below.close()
            threshold.close()
        }
        try await waitUntil("visible fraction sleeper") { clock.sleeperCount >= 1 }
        try await Task.sleep(for: .milliseconds(100))
        #expect(clock.sleeperCount == 1)
        clock.advance(by: .milliseconds(500))
        try await waitUntil("threshold viewed event") { thresholdSink.events.count == 1 }
        #expect(belowSink.events.isEmpty)
    }

    @Test func nestedVisibilityUsesCombinedArea() async throws {
        let clock = TestCommons.ManualClock()
        let belowSink = Sink()
        let aboveSink = Sink()
        let below = HostedView(
            NestedFractionRoot(sink: belowSink, clock: clock, top: 40),
            size: CGSize(width: 60, height: 100))
        let above = HostedView(
            NestedFractionRoot(sink: aboveSink, clock: clock, top: 20),
            size: CGSize(width: 80, height: 100))
        defer {
            below.close()
            above.close()
        }
        try await waitUntil("nested fraction sleeper") { clock.sleeperCount >= 1 }
        try await Task.sleep(for: .milliseconds(100))
        #expect(clock.sleeperCount == 1)
        clock.advance(by: .milliseconds(500))
        try await waitUntil("above threshold viewed event") { aboveSink.events.count == 1 }
        #expect(belowSink.events.isEmpty)
    }

    @Test func scrollingRestartsDwellAndDeduplicates() async throws {
        let model = Model()
        let sink = Sink()
        let clock = TestCommons.ManualClock()
        let hosted = HostedView(
            ScrollingRoot(model: model, sink: sink, clock: clock),
            size: CGSize(width: 100, height: 100))
        defer { hosted.close() }
        try await waitUntil("scroll initial sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(499))
        model.scrollFirst = false
        try await waitUntil("item removal cancellation") { clock.sleeperCount == 0 }
        model.scrollFirst = true
        try await waitUntil("scroll reappearance sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(499))
        #expect(sink.events.isEmpty)
        clock.advance(by: .milliseconds(1))
        try await waitUntil("scroll viewed event") { sink.events.count == 1 }
        model.scrollFirst = false
        try await Task.sleep(for: .milliseconds(100))
        model.scrollFirst = true
        try await waitUntil("scroll second reappearance sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(500))
        try await Task.sleep(for: .milliseconds(50))
        #expect(sink.events.count == 1)
    }

    @Test func sameAxisOuterViewportClipsExposure() async throws {
        let sink = Sink()
        let clock = TestCommons.ManualClock()
        let hosted = HostedView(
            SameAxisRoot(sink: sink, clock: clock),
            size: CGSize(width: 100, height: 200))
        defer { hosted.close() }
        try await Task.sleep(for: .milliseconds(150))
        #expect(clock.sleeperCount == 0)
        clock.advance(by: .seconds(1))
        #expect(sink.events.isEmpty)
    }

    @Test func lazyGridExposure() async throws {
        let sink = Sink()
        let clock = TestCommons.ManualClock()
        let hosted = HostedView(
            GridRoot(sink: sink, clock: clock),
            size: CGSize(width: 100, height: 100))
        defer { hosted.close() }
        try await waitUntil("lazy grid exposure sleeper") { clock.sleeperCount >= 1 }
        clock.advance(by: .milliseconds(500))
        try await waitUntil("lazy exposure viewed event") { sink.events.count == 1 }
    }
}
#endif
