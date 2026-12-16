import Foundation
import SwiftCommons

/// A typed value attached to an element.
public enum TrackingValue: Sendable, Hashable {
    /// A string value.
    case string(String)
    /// An integer value.
    case int(Int)
    /// A floating-point value.
    case double(Double)
    /// A Boolean value.
    case bool(Bool)
}

/// Validation for stable, lowercase snake-case location identifiers.
public enum TrackingIDRules {
    /// Returns whether `id` matches `^[a-z][a-z0-9_]{0,23}$`.
    public static func isValid(_ id: String) -> Bool {
        let bytes = Array(id.utf8)
        guard (1...24).contains(bytes.count), let first = bytes.first, (97...122).contains(first)
        else { return false }
        return bytes.dropFirst().allSatisfy {
            (97...122).contains($0) || (48...57).contains($0) || $0 == 95
        }
    }
}

/// A snapshot of a location and its inherited attributes.
public struct TrackedElement: Sendable, Hashable {
    /// The screen identifier.
    public let screen: String
    /// Container identifiers, outermost first.
    public let containers: [String]
    /// The position of the innermost container, if ordered.
    public let containerPosition: Int?
    /// The component identifier, or nil for the container itself.
    public let component: String?
    /// The component's position, if ordered.
    public let position: Int?
    /// Attributes inherited from containers and overridden by the element.
    public let attributes: [String: TrackingValue]
    /// Whether all location identifiers and the path depth are valid.
    public let isValid: Bool
}

/// An immutable screen and the containers entered within it.
public struct TrackingScope: Sendable, Hashable {
    private static let log = LibraryLogger(subsystem: "SwiftCommonsTracking").category("scope")

    /// The screen identifier.
    public let screen: String
    /// Container identifiers, outermost first.
    public let containers: [String]
    /// The position of the innermost container.
    public let containerPosition: Int?
    /// The merged container attributes.
    public let attributes: [String: TrackingValue]
    /// Whether the screen and all entered containers are valid.
    public let isValid: Bool

    /// Starts a scope at `screen`.
    public init(screen: some RawRepresentable<String>) {
        self.init(
            screen: screen.rawValue, containers: [], position: nil, attributes: [:],
            valid: Self.validate(screen.rawValue))
    }

    private init(
        screen: String, containers: [String], position: Int?,
        attributes: [String: TrackingValue], valid: Bool
    ) {
        self.screen = screen
        self.containers = containers
        self.containerPosition = position
        self.attributes = attributes
        self.isValid = valid
    }

    private static func validate(_ id: String) -> Bool {
        guard TrackingIDRules.isValid(id) else {
            log.warning("Invalid tracking identifier")
            return false
        }
        return true
    }

    /// Enters a container, replacing its position and merging attributes with inner values winning.
    public func container(
        _ id: some RawRepresentable<String>, position: Int? = nil,
        attributes: [String: TrackingValue] = [:]
    ) -> TrackingScope {
        let validID = Self.validate(id.rawValue)
        let validDepth = containers.count < 3
        if !validDepth { Self.log.warning("Tracking container depth exceeds three") }
        return TrackingScope(
            screen: screen, containers: containers + [id.rawValue], position: position,
            attributes: self.attributes.merging(attributes) { _, inner in inner },
            valid: isValid && validID && validDepth)
    }

    /// Captures a component, merging attributes with the component's values winning.
    public func component(
        _ id: some RawRepresentable<String>, position: Int? = nil,
        attributes: [String: TrackingValue] = [:]
    ) -> TrackedElement {
        let validID = Self.validate(id.rawValue)
        return TrackedElement(
            screen: screen, containers: containers, containerPosition: containerPosition,
            component: id.rawValue, position: position,
            attributes: self.attributes.merging(attributes) { _, inner in inner },
            isValid: isValid && validID)
    }

    /// Captures the innermost container, or nil when no container was entered.
    public var containerElement: TrackedElement? {
        guard !containers.isEmpty else { return nil }
        return TrackedElement(
            screen: screen, containers: containers, containerPosition: containerPosition,
            component: nil, position: nil, attributes: attributes, isValid: isValid)
    }
}

/// An interaction with a tracked element.
public enum TrackingEvent: Sendable, Hashable {
    /// An element satisfied its exposure policy.
    case viewed(TrackedElement)
    /// An element was tapped.
    case tapped(TrackedElement)
}

/// Receives tracking events. Implementations must be safe to call concurrently.
public protocol TrackingSink: Sendable {
    /// Receives one event.
    func record(_ event: TrackingEvent)
}

/// The minimum continuously visible fraction and dwell duration for an exposure.
public struct ExposurePolicy: Sendable, Hashable {
    /// The fraction of the element's area that must be visible.
    public let minVisibleFraction: Double
    /// The continuous dwell duration.
    public let minDuration: Duration

    /// Creates a policy. The fraction is clamped to 0...1 and duration to at least zero.
    public init(minVisibleFraction: Double = 0.5, minDuration: Duration = .milliseconds(500)) {
        self.minVisibleFraction =
            minVisibleFraction.isFinite ? min(max(minVisibleFraction, 0), 1) : 0.5
        self.minDuration = max(minDuration, .zero)
    }

    /// Half visible for 500 milliseconds.
    public static let `default` = ExposurePolicy()
}
