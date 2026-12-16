import SwiftCommonsTracking
import SwiftCommonsTrackingUI
import Testing

private struct ID: RawRepresentable {
    let rawValue: String
    init(_ rawValue: String) { self.rawValue = rawValue }
    init(rawValue: String) { self.rawValue = rawValue }
}

@Suite struct TrackingTests {
    @Test func orderedDeliveryDrainsBeforeFinishing() async {
        actor Recorder {
            var events: [TrackingEvent] = []
            func receive(_ event: TrackingEvent) async {
                await Task.yield()
                events.append(event)
            }
        }
        let recorder = Recorder()
        let sink = OrderedTrackingSink { await recorder.receive($0) }
        let item = TrackingScope(screen: ID("catalog")).component(ID("item"))
        sink.record(.viewed(item))
        sink.record(.tapped(item))
        await sink.finish()
        sink.record(.viewed(item))
        await sink.finish()
        #expect(await recorder.events == [.viewed(item), .tapped(item)])
    }

    @Test func identifiers() {
        for id in ["a", "a0_", String(repeating: "a", count: 24)] {
            #expect(TrackingIDRules.isValid(id))
        }
        for id in ["", "A", "_a", "0a", "a-b", "a/b", "é", String(repeating: "a", count: 25)] {
            #expect(!TrackingIDRules.isValid(id))
        }
    }

    @Test func scopeInheritanceAndIsolation() throws {
        let root = TrackingScope(screen: ID("catalog"))
        #expect(root.containerElement == nil)
        let outer = root.container(
            ID("shelf"), position: 4,
            attributes: [
                "item_id": .int(1), "shared": .string("outer"),
            ])
        let inner = outer.container(ID("group"), attributes: ["shared": .string("inner")])
        let item = inner.component(
            ID("item_card"), position: 7, attributes: ["shared": .string("item")])
        #expect(item.screen == "catalog")
        #expect(item.containers == ["shelf", "group"])
        #expect(item.containerPosition == nil)
        #expect(item.position == 7)
        #expect(item.attributes == ["item_id": .int(1), "shared": .string("item")])
        let container = try #require(inner.containerElement)
        #expect(container.component == nil)
        #expect(container.attributes["shared"] == .string("inner"))
        let sibling = outer.container(ID("other"), position: 2)
        #expect(sibling.containers == ["shelf", "other"])
        #expect(sibling.containerPosition == 2)
        #expect(sibling.attributes["shared"] == .string("outer"))
        #expect(root.containers.isEmpty)
    }

    @Test func invalidIdentifiersAndDepthPropagate() {
        let invalid = TrackingScope(screen: ID("Bad"))
        #expect(!invalid.component(ID("item")).isValid)
        let root = TrackingScope(screen: ID("catalog"))
        #expect(root.container(ID("bad-id")).containerElement?.isValid == false)
        #expect(!root.component(ID("bad-id")).isValid)
        let three = root.container(ID("one")).container(ID("two")).container(ID("three"))
        #expect(three.component(ID("item")).isValid)
        let four = three.container(ID("four"))
        #expect(four.containerElement?.isValid == false)
        #expect(!four.component(ID("item")).isValid)
    }

    @Test func ledgerKeysIgnorePositionAndAttributes() {
        let scope = TrackingScope(screen: ID("catalog")).container(ID("shelf"))
        let first = scope.component(ID("item"), position: 1, attributes: ["item_id": .int(1)])
        let moved = scope.component(ID("item"), position: 2, attributes: ["item_id": .int(2)])
        let other = scope.component(ID("other"))
        let ledger = ExposureLedger()
        #expect(ledger.markExposed(ExposureKey(element: first, identity: 1)))
        #expect(!ledger.markExposed(ExposureKey(element: moved, identity: 1)))
        #expect(ledger.markExposed(ExposureKey(element: moved, identity: 2)))
        #expect(ledger.markExposed(ExposureKey(element: other, identity: 1)))
        ledger.reset()
        #expect(ledger.markExposed(ExposureKey(element: first, identity: 1)))
    }

    @Test func concurrentLedgerMarks() async {
        let ledger = ExposureLedger()
        let element = TrackingScope(screen: ID("catalog")).component(ID("item"))
        let count = await withTaskGroup(of: Bool.self, returning: Int.self) { group in
            for _ in 0..<100 {
                group.addTask { ledger.markExposed(ExposureKey(element: element, identity: 1)) }
            }
            var count = 0
            for await first in group where first { count += 1 }
            return count
        }
        #expect(count == 1)
    }

    @Test func noSinkIsSafe() {
        let tracker = Tracker()
        let valid = TrackingScope(screen: ID("catalog")).component(ID("item"))
        tracker.tapped(valid)
        tracker.tapped(tracker.component(ID("item")))
    }

    @Test func typedValuesAndPolicy() {
        let values: [TrackingValue] = [.string("a"), .int(1), .double(1.5), .bool(true)]
        #expect(Set(values).count == 4)
        #expect(ExposurePolicy.default.minVisibleFraction == 0.5)
        #expect(ExposurePolicy.default.minDuration == .milliseconds(500))
        #expect(
            ExposurePolicy(minVisibleFraction: -1, minDuration: .seconds(-1)).minDuration == .zero)
        #expect(ExposurePolicy(minVisibleFraction: 2).minVisibleFraction == 1)
        #expect(ExposurePolicy(minVisibleFraction: .nan).minVisibleFraction == 0.5)
    }
}
