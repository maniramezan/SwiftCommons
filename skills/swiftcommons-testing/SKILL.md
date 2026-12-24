---
name: swiftcommons-testing
description: Use when writing Swift Testing tests for code built on SwiftCommons — time-dependent code using withRetry or Debouncer, LoadingState results, SwiftData models, or SyncEngine resources — via the SwiftCommonsTestSupport product (ManualClock, expectLoaded/expectFailed, makeInMemoryModelContext, makeInMemorySyncContainer, Box, recordingCall, DTO fixtures).
---

# Testing with SwiftCommonsTestSupport

Add the product to **test targets only**. It depends on `Testing`, and it must never be linked
into app targets.

```swift
.testTarget(name: "MyAppTests", dependencies: [
    "MyApp",
    .product(name: "SwiftCommonsTestSupport", package: "SwiftCommons"),
])
```

## Time: `ManualClock`

For SwiftUI tracking dwell, inject `TestCommons.ManualClock` via
`.environment(\.trackingClock, clock)`, wait with `try await clock.waitForSleepers(1)`,
then advance it synchronously. This is a Swift `Clock<Duration>`, not the
`SwiftCommonsTestSupport.ManualClock` adapter for `DelayClock`. Use a hosted view for
visibility and lifecycle tests; a tap and an exposure are independent events.
Install `RecordingTrackingSink` with `.trackingSink(sink)` and assert on `sink.viewed`,
`sink.tapped`, or `sink.events`.

`withRetry`, `withTimeout`, and `Debouncer` accept a `clock:`. In tests, inject the fake clock so no test sleeps
in real time.

```swift
import SwiftCommonsTestSupport
import Testing

@Test func manualSleepFinishesWhenAdvanced() async throws {
    let clock = ManualClock()
    async let sleep: Void = clock.sleep(for: .seconds(5))
    try #require(await clock.waitForSleepCount(1))
    await clock.advance(by: .seconds(5))
    try await sleep
}
```

Observe the expected cumulative sleep count with `waitForSleepCount` before advancing.
This bounded wait fails clearly if the work never reaches its sleep. In retry tests, observe
an additional sleep before advancing each retry delay. Await child tasks before inspecting
results. Production code should keep the default clock parameter; only tests pass one in.

For `withTimeout`, use separate manual clocks for the timeout and the operation. Observe a
sleep on each before advancing the desired winner. Assert `TimeoutError` for expiration,
`CancellationError` for parent cancellation, and zero pending waiters after awaiting the task.
Always cancel any stored test task in `defer` so a failed prerequisite does not leave it running.

The public `ManualClock` adapter uses TestCommons’ clock internally and keeps the `DelayClock` API.
ManualClock sleeps throw CancellationError and remove their waiter when the sleeping task is cancelled.
Cancelled sleeps do not require advancing the clock to finish. `sleepCount` counts
cumulative registered sleeps, including ones later cancelled. Use
`try await clock.waitForSleepCount(expectedCount)` to observe registration with a bounded
real-time deadline when superseded sleepers must register before cancellation.

## `LoadingState`

```swift
let items = try #require(expectLoaded(await viewModel.load()))   // records an issue if not .loaded
let error = expectFailed(state)                                  // returns LoadingError?
#expect(error?.isRetryable == true)
```

A cancelled `LoadingState.load` returns `.idle`. Assert `== .idle` for cancellation paths.
Assert `error.kind` when testing offline or timeout presentation; custom test errors can conform
to `LoadingErrorClassifiable` without importing a networking framework. Unknown errors retain
the generic safe message, and `TimeoutError` classifies as `.timedOut`.

## SwiftData

```swift
let context = try makeInMemoryModelContext(for: Item.self, Tag.self)   // fresh store per call
```

For previews or app bootstrap (not tests), use `ModelContainer.make(for:inMemory:)` from
`SwiftCommons`.

These helpers and `makeInMemorySyncContainer(for:)` need the default `SwiftData` trait. A
dependency declared with `traits: []` still gets the clock, `LoadingState` assertions, `Box`,
`recordingCall`, and the sync DTO `.fixture(...)` builders.

## Capturing from `@Sendable` closures

```swift
let calls = Box<[Request]>([])          // @MainActor; run the test on the main actor
let call = recordingCall(returning: response, into: calls)
```

## Sync

```swift
let container = try makeInMemorySyncContainer(for: Item.self)   // SyncMetadata included
let response = SyncResponseDTO<ItemChange>.fixture(
    mode: "full", serverChanges: [change], cursor: "c1", hasMore: false)
let ack = SyncAppliedDTO.fixture(key: "item-1", id: 42, status: "created")
```

`SyncEngine` isn't main-actor isolated, but marking sync tests `@MainActor` lets them read
`mainContext` rows and `Box` captures directly. Write a `call:` that mutates a `Box` as
`{ @MainActor request in … }`, since adapter closures are `@Sendable`. To test off-main sync, run the
engine over `SwiftDataBackgroundSyncStore(modelContainer:)` and assert from a fresh
`ModelContext(container)`. The `swiftcommons-sync` skill lists which behaviors to cover.

## Conventions

- Use Swift Testing (`@Test`, `#expect`, `#require`), not XCTest.
- Use descriptive names, including in fixtures (`firstFormatter`, not `f1`).
