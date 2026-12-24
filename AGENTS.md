# AGENTS.md

Primary agent guidance for this repository (Codex, Claude, and any other coding agent). Keep this file focused on repo-wide facts and conventions — this is the source of truth; other agent-instruction files (e.g. `CLAUDE.md`) should just point here.

## Project Overview

SwiftCommons is a Swift Package Manager library providing Foundation extensions and utilities. It targets macOS 15+, iOS 18+, and Mac Catalyst 18+ (declared for the whole package, with or without the `SwiftData` trait). The package uses Swift 6 language mode (`swift-tools-version: 6.2`) and its main library has no runtime dependencies. `SwiftCommonsTestSupport` uses TestCommons 0.5.0 or later for its fake clock.

## Build and Test

```bash
# Build the package
swift build

# Run all tests
swift test

# Build with verbose output
swift build -v

# Run the tests on an iOS simulator too; hosted SwiftUI lifecycles differ from macOS
xcodebuild test -scheme SwiftCommons-Package -destination 'platform=iOS Simulator,name=<device>'
```

Important: If using Swift development snapshots (6.3-dev), `swift test` may fail with linker errors (`ld: unknown option: -no_warn_duplicate_libraries`). This is a known toolchain bug. Tests work correctly on stable Swift releases.

See `CONTRIBUTING.md` for formatting and documentation conventions, and
`.github/workflows` for CI and Docs workflows.

## Package Traits

- `SwiftData` (**default**): gates every file that imports SwiftData — `Persistence/ModelContainer+Extensions.swift`,
  `Sync/SwiftDataSyncStore.swift`, `Sync/SyncMetadata.swift`, and in
  `SwiftCommonsTestSupport` `ModelContextFixtures.swift` plus `makeInMemorySyncContainer(for:)`.
  Wrap new SwiftData-dependent code (and its tests) in `#if SwiftData`, and gate as little as
  possible: types that compile without SwiftData stay available with `traits: []`.
- Don't indent code inside `#if` blocks (`indentConditionalCompilationBlocks` is `false` in
  `.swift-format`), so wrapping a whole file in a trait check doesn't re-indent it.
- `CSV` (opt-in): `CSV/CSV.swift`, wrapped in `#if CSV`.
- Verify all three configurations: `swift test` (defaults), `swift test --disable-default-traits`,
  and `swift test --enable-all-traits` (what CI's main run and the DocC build use). Passing
  `--traits CSV` alone turns the default `SwiftData` trait off; use `--traits defaults,CSV`.

## Package Structure

- `Sources/SwiftCommons`: the main library (extensions, dates, locales, logging, formatters, state,
  configuration, concurrency, CSV, persistence, sync — see below).
  - `Extensions`: Foundation extensions (Array, Optional, URL, String, Bundle, UUID, Duration, FixedWidthInteger, Locale, NumberFormatter)
  - `Dates`: Date/time utilities (Calendar extensions incl. inclusive date ranges, DateFormatter cache, `Date.relativeDescription(...)`)
  - `Locales`: `Language`, `Country`, and locale identifier helpers
  - `Logging`: OSLog `Logger` helpers, the SwiftCommons subsystem, and `SignpostRecorder`
  - `Formatters`: `DurationFormatter` for human-readable durations
  - `State`: `LoadingState<Value>` async data-loading state machine
  - `Configuration`: `ConfigValue` for lenient cross-type config coercion, environment loading, and property-list loading
  - `Concurrency`: `AsyncLock`, `AsyncSemaphore`, `AsyncBroadcaster`, `SingleFlight`, `Debouncer`, `withRetry(...)`, and the injectable `DelayClock` abstraction
  - `CSV`: lightweight CSV parsing/serialization helpers (behind the `CSV` package trait)
  - `Persistence`: `ModelContainer.make(for:inMemory:)` SwiftData bootstrap helper (behind the `SwiftData` trait)
  - `Sync`: store-independent sync engine. `SyncEngine`, `SyncResourceAdapter`, `SyncStore`,
    `SyncCheckpoint`, `SyncableModel`, `SyncState`, `SyncEvent`, and the DTOs are always available;
    `SwiftDataSyncStore`, `SwiftDataBackgroundSyncStore`, `SyncMetadata`, and the SwiftData
    conveniences are behind the `SwiftData` trait
  - `Errors`: `AnySendableError`, a value snapshot of any `Error`
- `Sources/SwiftCommonsTracking`: Foundation-only scoped tracking values, events, validation,
  exposure policy, and a thread-safe exposure ledger. It depends on `SwiftCommons` for logging.
- `Sources/SwiftCommonsTrackingUI`: the sole SwiftUI-importing product, binding scopes and
  visibility to SwiftUI without rendering UI. Keep the other library targets free of SwiftUI.
- `Sources/SwiftCommonsTestSupport`: a separate library product with test-only helpers for consumers
  of `SwiftCommons` (fake clock, `LoadingState` assertions, in-memory SwiftData context helper, and
  sync fixtures: `makeInMemorySyncContainer(for:)`, `SyncResponseDTO.fixture(...)`,
  `SyncAppliedDTO.fixture(...)`). Depends on `SwiftCommons`, `SwiftCommonsTracking`, and `TestCommons`; never add app-facing (non-test) APIs here.
- `Sources/SwiftCommonsSpeech`: a separate library product for on-device speech (depends on
  `SwiftCommons`). `Recognition` (`SpeechRecognitionSession` over `SpeechAnalyzer`/`AVAudioEngine`,
  `SpeechTranscript`, `SpeechModelAssets`), `Synthesis` (`SpeechSynthesisSession` over
  `AVSpeechSynthesizer`, `SpeechVoice`), `Alignment` (`TranscriptAlignment` for read-aloud
  grading), and `Permissions`. Live APIs are `@available(iOS 26, macOS 26, *)`; the rest follow the
  package minimums. Keep hardware-bound code in the thin live adapters
  (`SpeechRecognitionSession`, `SpeechModelAssets`, `SpeechRecognitionPermissions`), which CI
  excludes from the coverage gate because they need a microphone, TCC prompts, or model downloads.
  Everything else (mapping, metering, tap processing, voice ranking, event routing, alignment)
  must stay unit-tested.
  `AudioLevelMeter` computes RMS with Accelerate's `vDSP_rmsqv`.
- `Tests/SwiftCommonsTests`: Swift Testing coverage mirroring the `Sources` structure (covers
  `SwiftCommons`, `SwiftCommonsTestSupport`, and `SwiftCommonsSpeech` under `Speech/`). Keep a
  single test target: the CI coverage gate reads one test bundle.

## Key APIs and Patterns

- Safe array access with optional or defaulted subscripts (`Array+Extensions`).
- `Optional.ifNil(_:)` for defaulting optionals.
- `String.trimmed`, `.isBlank`, `.nilIfBlank` for normalizing text input; `String.ensuringStarts(with:)`
  prepends a missing first character.
- `StringParsable` gives `T(parsing:)` for `Bool` (lenient: true/false, 1/0, yes/no, on/off), `Int`,
  and `Double`; `String(flag:)` encodes a boolean flag.
- `BidirectionalCollection.trimmingSuffix(while:)`, `.trimmingSuffix(_:)` (one matching sequence, or
  a regex) and the mutating `trimSuffix` overloads mirror the standard library's prefix trimming and
  return a subsequence. `Character.isAlphanumeric` is the Unicode letter-or-number check.
- `Bundle.appVersion`, `.buildNumber`, `.versionAndBuildNumber` for app version display.
- `AppVersion(string:)` compares numeric marketing versions, defaults missing components to zero,
  and ignores suffixes; it does not implement semantic-version prerelease precedence.
- `UUID` extensions for byte access and deterministic generation. `UUID(namespace:name:)` is the
  RFC 4122 name-based (v5, SHA-1) UUID, with `dnsNamespace`/`urlNamespace`/`oidNamespace`/`x500Namespace`.
  `UUID.deterministicMD5(from:)` is *not* a standard v3 UUID (no namespace, no version/variant bits)
  and its output must stay unchanged because stored ids depend on it.
- `Duration.timeInterval` bridges `Duration` to `TimeInterval`.
- `DecodingError.debugSummary` renders the failure kind, key/type, and a readable coding path
  (`typeMismatch Int at items[2].user.id`, `<root>` for an empty path) without decoded values;
  only `Index N`-style keys become subscripts, so `Int`-backed `CodingKeys` keep their names.
- `URL` adopts `ExpressibleByStringLiteral` using `@retroactive` (Swift 6).
- `DateFormatter.formatter(...)` caches per-thread instances via `Thread.current.threadDictionary`.
- `NumberFormatter.formatYear(_:locale:)`, `.formatDay(_:locale:)`, `.formatOrdinal(_:locale:)`,
  `.formatCurrency(_:currencyCode:locale:)`, `.formatDecimal(_:fractionDigits:usesGroupingSeparator:locale:)`,
  and `.formatPercent(_:fractionDigits:locale:)` cache formatters per-thread and per (purpose, locale)
  the same way.
- `FormatterCache.formatter(for:make:)` is the generic per-thread cache behind all of the above: one
  formatter per (formatter type, key type, key, thread), never evicted, so keys must come from a
  bounded set of configurations. `MeasurementFormatter.cached(unitStyle:unitOptions:locale:)` is
  the ready-made use of it for measurements.
- `Date.relativeDescription(to:unitsStyle:locale:)` wraps `RelativeDateTimeFormatter` with the same
  per-thread caching pattern (e.g. "1 hour ago").
- `Calendar` extensions provide date math (start of week/month, month symbols, adding months/years,
  inclusive date ranges via `dates(from:through:)`).
- `CalendarArithmetic.gridDates(in:)` pads a valid month identity to complete weeks of day starts,
  respecting `firstWeekday` and era/leap-month identity; padding can lie outside that identity.
- `Language` and `Country` enums are curated ISO code subsets (not exhaustive).
- `Locale.identifier(language:country:)` plus `Locale.Identifiers` convenience constants.
- Logging helpers built on OSLog with public/private convenience methods and context helpers.
- `LibraryLogger(subsystem:defaultLevel:)` is a level-gated logger for *library* packages: the level
  (`LibraryLogger.Level`, `off`...`debug`, default `.warning`) lives in a lock-free `Atomic<Int>`
  per instance (no process-wide setting; reading it never takes a lock), `category(_:)` returns a `Category` whose
  `debug`/`info`/`warning`/`error` log messages public and `url:`/`error:` details private.
  Messages are `@autoclosure`s, so skipped levels never build their strings.
- `SignpostRecorder` wraps `OSSignposter` (`measure(_:_:)` sync and async, `begin`/`end` for
  interval pairs driven by separate callbacks, `event(_:)`, `isEnabled`). Every entry point
  short-circuits when no profiler is attached, so call sites need no `#if` guards. Interval names
  are `StaticString` because the unified logging system records them by pointer. The async
  `measure` and `begin` allocate a fresh signpost ID so overlapping intervals are not paired with
  each other by the default `.exclusive` ID.
- `DurationFormatter.format(seconds:)` and `.format(_ duration: Duration)` render compact `m:ss` /
  `h:mm:ss` durations (the `Duration` overload truncates fractional seconds toward zero).
- `AnySendableError(error)` snapshots any error as a `Hashable` value (`typeName`, `domain`, `code`,
  `description`, and `localizedDescription` via `LocalizedError`); it doesn't nest, and
  `identity` is its `typeName (domain code)` log identity — the single definition of that format,
  which `ErrorLogSummary` uses, so a wrapped error is logged as the error it wraps.
- `LoadingState<Value>` models idle/loading/loaded/failed screen state; `LoadingState.load { ... }`
  runs a throwing async operation and maps the outcome; `LoadingError(from:)` redacts internal
  error details behind safe offline/timeout messages or a generic fallback. `LoadingErrorClassifiable`
  supplies `LoadingErrorKind`; `LoadingState.map` transforms the loaded value; `RefreshableLoadingState`
  wraps a state plus `lastValue` (`beginLoading()` / `finish(with:)`, deliberately two sync mutations
  so no exclusive access spans the `await`) to keep stale content visible while reloading; apps can map `LoadingError.kind` to localized copy.
- `ConfigValue` is a `bool`/`string`/`int`/`double` enum with lenient coercion accessors
  (`boolValue`, `stringValue`, `intValue`, `doubleValue`); `ConfigValue.environment(_:)` loads
  `[String: ConfigValue]` from `ProcessInfo.environment` (or an injected dictionary) for tests;
  `ConfigValue.propertyList(_:)` loads from a decoded plist dictionary, detecting real `Bool`
  values via `CFGetTypeID`/`CFBooleanGetTypeID` since NSNumber bridging makes `0`/`1` respond
  `true` to a naive `as? Bool` check.
- `AsyncLock` is a FIFO async mutex for serializing work across `await` suspension points; use
  `withLock { ... }` (releases on throw) rather than hand-paired `lock()`/`unlock()`. Not reentrant.
- `AsyncSemaphore` is a counting async semaphore (`wait()`/`signal()`/`withPermit { ... }`) for
  capping concurrent access (e.g. limiting parallel network requests). `withPermit`, like
  `AsyncLock.withLock`, runs its body on the caller's actor, so the body may capture non-`Sendable` state.
- `wait()` and `lock()` ignore cancellation (a cancelled waiter still queues and acquires). The
  `lockCancellable()`/`withLockCancellable`/`waitCancellable()`/`withPermitCancellable` variants throw
  `CancellationError` and leave the queue instead; a waiter cancelled that way never held the
  lock/permit, so it must not `unlock()`/`signal()`. Both share `AsyncWaiterQueue` (over `FIFOQueue`).
- `AsyncBroadcaster<Element>` fans one source out to many `AsyncStream`s (`makeStream()`,
  `yield(_:)`, `finish()`, optional latest-value replay). A final class guarded by
  a `Mutex`: streams register synchronously in `makeStream()` and unregister
  synchronously on termination, so an immediately cancelled consumer can't leak.
- `Debouncer` (actor) coalesces rapid repeated calls into one action after a quiet period;
  `flush()` runs the pending action now (at most once) and `cancel()` drops it. Its timer task holds
  `self` weakly so a dropped debouncer still deinitializes.
- `Throttler` (actor) runs the first call immediately, then coalesces calls inside `interval` into one
  trailing run (or drops them with `runsTrailingCall: false`); both use an injectable `DelayClock`.
- `withRetry(attempts:delay:clock:operation:)` retries a throwing async operation with a fixed delay.
- `withTimeout(_:clock:operation:)` races work against a delay, cancels the loser, and waits for
  cleanup. Cancellation is cooperative, so the duration is not a hard deadline. `TimeoutError`
  classifies as `.timedOut`; parent cancellation remains `CancellationError`.
- `withRetry(attempts:backoff:clock:shouldRetry:operation:)` takes a `RetryBackoff` (`.constant`,
  or `.exponential(baseDelay:multiplier:maxDelay:jitter:jitterSource:)`, capped before jitter)
  and a `shouldRetry` predicate; the fixed-delay overload is built on `.constant`.
- `DelayClock` is the injectable clock protocol behind `withRetry`, `withTimeout`, and `Debouncer`'s delays
  (default: `LiveClock`, backed by `Task.sleep(for:)`). These APIs default to the
  real clock; tests can inject `ManualClock` (in `SwiftCommonsTestSupport`) to avoid
  real-time waits.
- `SingleFlight<Key, Value>` (actor) coalesces concurrent `value(for:operation:)` calls per key into
  one task; `cancel(_:)`/`cancelAll()` detach the flight, and a flight-ID check turns a cancelled
  flight's late result into `CancellationError`. Nothing is cached after a flight finishes.
- `CSV` provides lightweight CSV parsing/serialization; gated behind the `CSV` package trait to
  keep it opt-in. `parseRows(_:delimiter:)` scans UTF-8 bytes (so the delimiter is an ASCII
  `CSV.Delimiter`: `.comma`, `.semicolon`, `.tab`, `.pipe`, or `Delimiter(_:)`); only `\n`, `\r`, and
  `\r\n` end a row, and a leading BOM is skipped. `parseRecords`/`serializeRecords` are the
  header-keyed (`[[String: String]]`) forms.
- `ModelContainer.make(for:inMemory:)` is a thin bootstrap over `ModelContainer.init(for:configurations:)`
  for the common single-store, persistent-vs-in-memory case (apps, previews, and tests). An
  array-taking overload (`make(for: [any PersistentModel.Type], inMemory:)`) exists for callers that
  only know the model types dynamically.
- `SyncEngine<Store: SyncStore>` (`Sendable`, not actor-bound) drives offline sync for rows conforming to `SyncableModel`; each resource plugs in via a `SyncResourceAdapter<Model, Upsert, Delete, Change, Context>` (struct of `@Sendable` closures) and the engine owns the contract (ack guard, pending guard, full-snapshot reconciliation, pagination drain, full-resync recovery).
- `SyncStore` is the persistence seam: `transaction(_:)` runs a synchronous `@Sendable (Context) throws -> T` body atomically in the store's own isolation, and the `SyncCheckpoint` is read and written only through that `Context`, so a page's rows and cursor commit together. Models never leave a transaction; only `Sendable` DTOs, sent versions, and keys cross the network `await`s. The ack guard re-fetches pending rows inside the ack transaction and compares `localUpdatedAt` to the pushed value. Engine-made row changes (acks, tombstones) go through the adapter's `persist` closure (a no-op for SwiftData's live objects).
- SwiftData layer: `SwiftDataSyncStore` (main actor, `mainContext`, no rollback since the context is shared with the app) and `SwiftDataBackgroundSyncStore` (`@ModelActor`, private context, rolls back on throw), both storing checkpoints in `SyncMetadata`. `SwiftDataSyncEngine` / `SwiftDataSyncAdapter<M, U, D, C>` typealiases, `SyncEngine(modelContainer:)`, and a `persist`-less adapter init keep SwiftData call sites short.
- `SyncableModel` refines `SendableMetatype` (no `AnyObject`), so struct rows work and conformances can't be actor-isolated; MainActor-default modules need no annotation on `@Model` conformers. `Tests/SwiftCommonsTests/Sync/SQLiteSyncStoreTests.swift` is a test-only SQLite store with struct rows that covers the engine with no traits.
- `SyncAppliedDTO.status` and `SyncResponseDTO.mode` stay raw strings for wire compatibility; use
  `statusKind` (`SyncAppliedDTO.Status`) and `modeKind` (`SyncResponseMode`) to branch on them. Both
  decode every string, keeping unrecognized ones as `.unknown(String)`, so a server adding an outcome
  never breaks decoding.
- `SyncableModel` requires `isTombstoned`, NOT `isDeleted`: on a SwiftData `@Model` a stored `isDeleted` is shadowed by `PersistentModel.isDeleted` (context hard-delete state), so writes don't read back on the live object. Never name a soft-delete flag `isDeleted` on a `@Model`.
- `SwiftCommonsTestSupport` (separate product) provides: `ManualClock` (fake, manually
  advanced `DelayClock` — use bounded `waitForSleepCount` before calling `advance(by:)` to avoid racing
  against code under test that hasn't registered its sleep yet); `expectLoaded(_:)`/`expectFailed(_:)`
  for asserting on `LoadingState`; `makeInMemoryModelContext(for:)` for a ready-to-use SwiftData
  `ModelContext`; and `Box<Value>` (`@MainActor` mutable capture reference) plus `recordingCall(returning:into:)`
  for recording requests made through a `SyncResourceAdapter`'s `call:` closure in tests;
  `makeInMemorySyncContainer(for:)` (adds `SyncMetadata` to the schema automatically) and
  `SyncResponseDTO.fixture(...)` / `SyncAppliedDTO.fixture(...)` DTO builders with test defaults;
  `RecordingTrackingSink` (thread-safe `TrackingSink` with `events`, `viewed`, and `tapped`).

## Working Agreement

- Keep changes minimal and focused; prefer extending existing patterns over introducing new abstractions.
- Maintain Swift 6 language mode and platform minimums; avoid new dependencies unless explicitly requested.
- Public APIs should include doc comments and follow existing naming and formatting.
- Update or add tests in `Tests/SwiftCommonsTests` for any behavior changes.

## Code Style Notes

- 4-space indentation and clear, concise documentation comments on public APIs.
- Small, self-contained helpers often use `@inlinable` to match existing style.
- Date and number formatting utilities should respect thread-safety constraints and existing caching patterns.
- Avoid adding new dependencies without discussion; keep the library lightweight.

## Common Paths

- Sources: `Sources/SwiftCommons/`
- Test support (separate product): `Sources/SwiftCommonsTestSupport/`
- Tests: `Tests/SwiftCommonsTests/`
- DocC catalogs: one `<Module>.docc` per module under `Sources/<Module>/`. `scripts/docs/generate.sh`
  builds all five into one combined site (`--enable-experimental-combined-documentation`), and CI
  runs `docc convert --warnings-as-errors --analyze` on each catalog, so a new public symbol's
  doc comment and any `` ``Symbol`` `` link must resolve within its own module.

## Consumer Agent Skills

`skills/*/SKILL.md` are skills.sh skills for *apps that depend on* SwiftCommons (not guidance for
working in this repo). When a public API is added, renamed, or changes behavior, update the
matching skill (`swiftcommons` API map/pitfalls, `swiftcommons-sync`, `swiftcommons-testing`) in
the same PR.

## When Updating

- Add or update tests under `Tests/SwiftCommonsTests` for behavior changes.
- If you discover repo-wide guidance helpful to other agents, add it here (not in `CLAUDE.md`).

## Conditional body readability

Short, obvious early exits may stay on one line (for example, `guard let self else { return }`).
Use multiline bodies for complex conditions, error construction, or meaningful work.
This is a review guideline; Apple’s official `swift format` remains the only formatting tool.
