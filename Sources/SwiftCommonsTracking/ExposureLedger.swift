import Foundation
import Synchronization

/// A location and caller-defined identity; positions and attributes do not affect identity.
///
/// The identity must be an immutable, thread-safe value for the lifetime of the key.
/// `AnyHashable` cannot express this requirement in Swift's type system.
public struct ExposureKey: Hashable, @unchecked Sendable {
    private let screen: String
    private let containers: [String]
    private let component: String?
    private let identity: AnyHashable

    /// Identifies an element independent of its position or attributes.
    public init(element: TrackedElement, identity: AnyHashable) {
        self.screen = element.screen
        self.containers = element.containers
        self.component = element.component
        self.identity = identity
    }
}

/// A thread-safe set of identities exposed in one appearance.
public final class ExposureLedger: Sendable {
    private let keys = Mutex<Set<ExposureKey>>([])

    /// Creates an empty ledger.
    public init() {}

    /// Returns true only for the first mark of `key` since the last reset.
    public func markExposed(_ key: ExposureKey) -> Bool {
        keys.withLock { $0.insert(key).inserted }
    }

    /// Starts a new appearance.
    public func reset() {
        keys.withLock { $0.removeAll() }
    }
}
