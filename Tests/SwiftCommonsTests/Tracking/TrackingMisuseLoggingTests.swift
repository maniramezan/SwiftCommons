import SwiftCommonsTrackingUI
import Synchronization
import Testing

@testable import SwiftCommons
@testable import SwiftCommonsTracking

private struct ID: RawRepresentable {
    let rawValue: String
    init(_ rawValue: String) { self.rawValue = rawValue }
    init(rawValue: String) { self.rawValue = rawValue }
}

@Suite struct TrackingMisuseLoggingTests {
    private func warnings(_ body: () -> Void) -> Int {
        let count = Mutex(0)
        let logger = LibraryLogger(subsystem: "TrackingTests", defaultLevel: .warning) {
            level, category in
            guard level == .warning, category == "scope" else { return }
            count.withLock { $0 += 1 }
        }
        TrackingLog.$scope.withValue(logger.category("scope"), operation: body)
        return count.withLock { $0 }
    }

    @Test func validUseIsSilent() {
        #expect(
            warnings {
                _ = TrackingScope(screen: ID("catalog"))
                    .container(ID("one")).container(ID("two")).container(ID("three"))
                    .component(ID("item"))
            } == 0)
    }

    @Test func invalidScreenWarnsOnce() {
        #expect(
            warnings {
                _ = TrackingScope(screen: ID("Bad")).container(ID("shelf")).component(ID("item"))
            } == 1)
    }

    @Test func eachInvalidContainerAndComponentWarns() {
        #expect(
            warnings {
                _ = TrackingScope(screen: ID("catalog"))
                    .container(ID("bad-id")).component(ID("bad id"))
            } == 2)
    }

    @Test func excessiveDepthWarns() {
        #expect(
            warnings {
                _ = TrackingScope(screen: ID("catalog"))
                    .container(ID("one")).container(ID("two")).container(ID("three"))
                    .container(ID("four"))
            } == 1)
    }

    @Test func componentOutsideAScreenWarns() {
        #expect(warnings { _ = Tracker().component(ID("item")) } == 1)
    }

    @Test func defaultLoggerReportsWarnings() {
        #expect(TrackingLog.scope.name == "scope")
    }
}
