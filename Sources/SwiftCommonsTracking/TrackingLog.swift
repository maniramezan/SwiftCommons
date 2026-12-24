import SwiftCommons

/// The logger that reports misused identifiers and scopes.
enum TrackingLog {
    /// Task-local so a test can observe its own messages while other tests run in parallel.
    @TaskLocal static var scope = LibraryLogger(subsystem: "SwiftCommonsTracking")
        .category("scope")
}
