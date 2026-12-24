import SwiftCommonsTestSupport
import SwiftCommonsTracking
import Testing

@Suite struct RecordingTrackingSinkTests {
    private enum ID: String {
        case catalog, item
    }

    private let element = TrackingScope(screen: ID.catalog).component(ID.item, position: 1)

    @Test func keepsArrivalOrderAndSplitsByKind() {
        let sink = RecordingTrackingSink()
        let other = TrackingScope(screen: ID.catalog).component(ID.item, position: 2)
        sink.record(.viewed(element))
        sink.record(.tapped(other))
        sink.record(.viewed(other))
        #expect(sink.events == [.viewed(element), .tapped(other), .viewed(other)])
        #expect(sink.viewed == [element, other])
        #expect(sink.tapped == [other])
        sink.removeAll()
        #expect(sink.events.isEmpty)
    }

    @Test func acceptsConcurrentEvents() async {
        let sink = RecordingTrackingSink()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<100 {
                group.addTask { sink.record(.viewed(element)) }
            }
        }
        #expect(sink.events.count == 100)
    }
}
