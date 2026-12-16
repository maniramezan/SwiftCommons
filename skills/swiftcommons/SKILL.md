---
name: swiftcommons
description: Use when writing or reviewing Swift code in an app or package that depends on SwiftCommons (github.com/maniramezan/SwiftCommons). Maps common hand-rolled helpers (safe subscripts, blank-string checks, cached formatters, retry, debounce, async locks, loading state, config parsing, OSLog logging, signposts, SwiftData containers) to the SwiftCommons API, and lists the library's correctness pitfalls.
---

# SwiftCommons

SwiftCommons is a dependency-free Swift 6 library (iOS 18+, macOS 15+, Mac Catalyst 18+) of
Foundation extensions and app utilities. Before writing a helper, check this table. If the
project imports `SwiftCommons`, use the library API instead of reimplementing it.

## Reach for this instead of hand-rolling

| Need | Use |
|---|---|
| Bounds-checked element | `array[safe: i]` → `Element?`; `array[i, default: x]` |
| Bounds-clamped slice | `array[safe: 2..<10]` |
| Optional fallback with lazy default | `optional.ifNil(expensiveDefault())` |
| Store / compare an arbitrary error as a value | `AnySendableError(error)` (keeps type, domain, code, descriptions; `Hashable`; `.identity` for log identity) |
| Trim / blank checks | `text.trimmed`, `text.isBlank`, `text.nilIfBlank` |
| Trim suffixes | `text.trimmingSuffix(".json")`, `text.trimmingSuffix(while: { $0 == "/" })`, or `text.trimmingSuffix(regex)`; mutate with the matching `trimSuffix` overload |
| Add a missing first character | `text.ensuringStarts(with: "/")` (empty becomes `"/"`; repeated prefixes stay intact) |
| Unicode letter or number | `character.isAlphanumeric`; combine with `.isASCII` for ASCII-only validation |
| Parse config text | `T(parsing:)` for any `StringParsable` type: `Bool(parsing:)` (true/false, 1/0, yes/no, on/off), `Int(parsing:)`, `Double(parsing:)`; conform your own type to `StringParsable` to join in |
| Log a decode failure | `logger.errorPublic("Decode failed: \(decodingError.debugSummary)")` → `keyNotFound 'id' at items[2].user` |
| Encode a boolean flag | `String(flag: true)` → `"1"` |
| Remote/env/plist config | `ConfigValue.environment()`, `ConfigValue.propertyList(_:)`, `.boolValue` / `.intValue` / `.doubleValue` |
| App version label | `Bundle.main.versionAndBuildNumber` → `"2.3.1 (142)"` |
| Compare app versions | `AppVersion(string:)` → `Comparable` numeric version; missing components become zero and suffixes are ignored |
| Stable ID from a string | `UUID(namespace: myNamespace, name: string)` for a standards-compliant name-based (v5) UUID; `UUID.deterministicMD5(from:)` only to reproduce existing stored ids (it is not a valid v3 UUID; not for security) |
| `Duration` → `TimeInterval` | `duration.timeInterval` |
| Fixed date pattern | `DateFormatter.formatter(.yyyyMMdd)` and the other `FormatType` cases |
| Localized date | `DateFormatter.formatter(template: "yMMMd", calendar: .current)` or `formatter(dateStyle:timeStyle:)` |
| "1 hour ago" | `date.relativeDescription()` |
| Numbers | `NumberFormatter.formatCurrency(_:currencyCode:)`, `.formatDecimal`, `.formatPercent`, `.formatOrdinal` |
| Measurements ("5 km") | `MeasurementFormatter.cached(unitStyle:unitOptions:locale:)` |
| Any other cached `Formatter` | `FormatterCache.formatter(for: key) { makeFormatter() }` (one instance per key per thread, never evicted: use a small fixed set of keys) |
| `m:ss` / `h:mm:ss` | `DurationFormatter.format(seconds:)` or `DurationFormatter.format(_ duration: Duration)` |
| Calendar math | `calendar.startOfMonth(for:)`, `numberOfDays(in:year:)`, `dates(from:through:)`; era/leap-month-safe months via `CalendarArithmetic` + `MonthIdentifier` |
| Month grid dates | `CalendarArithmetic(calendar: calendar).gridDates(in: month)` → `[Date]?`, padded to complete weeks using `firstWeekday` |
| Screen loading state | `LoadingState<Value>` with `state = await .load { try await fetch() }` |
| Keep old content visible while reloading | `RefreshableLoadingState<Value>`: `beginLoading()`, then `finish(with: await .load { … })`; read `displayValue` / `isRefreshing` |
| Transform a loaded value | `state.map { … }` |
| Safe loading failure categories | `LoadingError.kind` (`.offline`, `.timedOut`, `.other`); domain errors can conform to `LoadingErrorClassifiable` |
| Serialize async work across awaits | `try await lock.withLock { … }` (`AsyncLock`) |
| Deduplicate concurrent identical requests | `try await singleFlight.value(for: key) { … }` (`SingleFlight<Key, Value>`) |
| Cap concurrency | `AsyncSemaphore(value: n).withPermit { … }` |
| Stop waiting for a lock/permit when the task is cancelled | `lock.withLockCancellable { … }`, `semaphore.withPermitCancellable { … }` (throw `CancellationError`); plain `lock()` / `wait()` keep queuing after cancellation |
| Fan one source out to many `AsyncStream`s | `AsyncBroadcaster<T>()` → `makeStream()` / `yield(_:)` / `finish()`; `replaysLatest: true` for current-value streams |
| Debounce | `await Debouncer(delay: .milliseconds(300)).run { … }`; `await debouncer.flush()` runs the pending action now (e.g. on screen close) |
| Throttle (at most once per interval, first call immediate) | `await Throttler(interval: .seconds(1)).run { … }` |
| Retry | `try await withRetry(attempts: 3, delay: .seconds(1)) { … }` |
| Time out async work | `try await withTimeout(.seconds(10)) { … }`; inject `clock:` for tests |
| Retry with exponential backoff / only some errors | `withRetry(attempts:backoff:clock:shouldRetry:operation:)` with a `RetryBackoff`: `.constant(_)` or `.exponential(baseDelay:multiplier:maxDelay:jitter:jitterSource:)` (capped before jitter); `shouldRetry` returns `false` to rethrow immediately |
| SwiftData container | `try ModelContainer.make(for: A.self, B.self, inMemory: isPreview)` |
| Measure hot paths | `SignpostRecorder(subsystem:category:).measure("name") { … }` |
| Logging inside a library package (user-controlled level) | `LibraryLogger(subsystem:)` + `.category("network")`; users call `setLevel(.debug)` |
| Offline sync | `SyncEngine` + `SyncResourceAdapter` over a `SyncStore` (SwiftData main/background, or your own GRDB/SQLite store) — see the `swiftcommons-sync` skill |
| On-device speech-to-text (live mic) | `SwiftCommonsSpeech` product: `SpeechRecognitionSession().start(SpeechRecognitionConfiguration(locale:autoStopAfterSilence:))` → `.ready` / `.audioLevel` / `.transcript(SpeechTranscript)` / `.silenceDetected`; depend on `SpeechRecognizing` for fakes |
| Speech permissions / model download | `SpeechRecognitionPermissions.requestAll()`, `SpeechModelAssets.status(for:)` / `.install(for:progress:)` |
| Text-to-speech | `SpeechSynthesisSession().speak(SpeechSynthesisRequest(text:languageCode:))` → `AsyncStream<SpeechSynthesisEvent>`; `SpeechVoice.best(for: "en-US")` |
| Grade a read-aloud attempt | `TranscriptAlignment.align(reference:heard:)` → per-word `.match` / `.lowConfidence` / `.substitution` / `.omission` / `.insertion`, `.score`, `.completeness` |
| Scoped interactions and exposure | `SwiftCommonsTracking` for `TrackingScope`, `TrackingValue`, `TrackingSink`, `OrderedTrackingSink` for serial asynchronous delivery, and `ExposureLedger`; `SwiftCommonsTrackingUI` for `trackingScreen`, `trackingContainer`, `trackingExposure`, `trackingSink`, and `tracker` |

## Logging conventions

- Create loggers with `Logger.forType(subsystem: "<AppName>", FeatureType.self)`.
- Log failures with `logger.error("What failed", error: error, context: "feature=… action=… id=…")`.
  The message, the context, and the error's type, domain and code are logged **public**. Only
  `localizedDescription` is private. So put IDs and state in `context`, never user-entered
  values or personal data.
- Use `infoPublic` / `debugPublic` for non-sensitive text and `infoPrivate` / `debugPrivate` for
  anything user-derived.
- Log before and after async operations; `traceEntry` / `traceExit` help when tracing control
  flow.

## Pitfalls

- **Tracking scopes flow down the view tree.** A closure in the same body that applies
  `trackingContainer` still sees its parent's tracker: build a child with `tracker.container(...)`
  and capture its component by value. Screens need a concrete root with `trackingScreen`; a
  separate presented screen must install its own. Set `exposurePaused` while covered by a
  presentation. Use `.presence` for non-scrolling content; the default intersects view geometry
  with the screen and nearest horizontal and vertical scroll viewports and checks the native
  visibility signal. Arbitrary custom clips and combined multiple same-axis clips are not fully
  measurable with these APIs.
  Positions and attributes do not affect exposure identity. Use immutable, thread-safe identity
  values, and provide a new identity for a logically new item. Invalid identifiers never emit.
  Sink installation must wrap the screen or be inside it; without a sink tracking is a no-op.
- **Sequence suffixes trim once.** `trimmingSuffix("/")` removes one trailing slash; `trimmingSuffix(while: { $0 == "/" })` removes all trailing slashes. These return a subsequence, like Swift’s existing `trimmingPrefix` APIs. Use the standard library for prefix trimming.

- **`debugPublic` and friends build the message eagerly.** `Logger.debugPublic(_:)` takes a
  `String`, so interpolation runs even when debug logs aren't collected. Keep hot-path messages
  cheap, or use `LibraryLogger`, whose messages are `@autoclosure`s that skipped levels never build.
- **Cached formatters are shared per thread.** Treat the returned `DateFormatter` /
  `NumberFormatter` as read-only. Never set `dateFormat`, `locale`, etc. on it, and don't pass it
  across tasks or threads.
- **Numeric `FormatType` patterns ignore the locale.** `yyyyMMdd`, `MMddyyyy`, `ddMMyyyy`,
  `ddMMyyyyDotted`, `HHmm`, `HHmmss` and `yyyyMMddHHmm` always render Gregorian with ASCII digits
  (`en_US_POSIX`), which suits storage and APIs. For dates shown to users, use a template or style
  formatter.
- **`AsyncLock` isn't reentrant.** Calling `withLock` inside its own critical section deadlocks.
  `unlock()` is actor-isolated, so `defer { lock.unlock() }` doesn't compile; use `withLock`.
- **`Debouncer` waits for calls to stop; `Throttler` runs at a steady rate.** For a search box use
  `Debouncer`; for scroll or draft-saving while input continues use `Throttler`.
- **`Debouncer.run` must be awaited.** From synchronous code, wrapping it in `Task { await … }`
  can reorder calls.
- **`LoadingState.load` maps cancellation to `.idle`, not `.failed`.** `LoadingError(from:)`
  uses safe offline/timeout messages for `LoadingErrorClassifiable`, native offline-class
  (not connected, connection lost, data not allowed, host/DNS failures) and timeout URL errors, and `TimeoutError`; other failures use the generic message. Map `.kind` to
  app-localized strings or construct `LoadingError(message:isRetryable:requiresSignIn:kind:)`.
- **Timeout cancellation is cooperative.** `withTimeout` cancels the losing child and waits
  for cleanup. An operation that ignores cancellation can exceed the duration. Parent
  cancellation throws `CancellationError`; zero/negative durations throw `TimeoutError`
  without starting the operation.
- **`AppVersion` is a marketing-version comparison.** `2.4`, `2.4.0-preview`, and `2.4.0+42`
  compare equal. Do not use it when semantic-version prerelease precedence matters.
- **Month grids contain padding.** `gridDates(in:)` returns `nil` for invalid/mismatched
  identities. Use `arithmetic.month(containing: date) == month` to distinguish actual month
  days from padding, including leap months and months split across eras.
- **`URL` conforms to `ExpressibleByStringLiteral`.** Only use literals for known-good
  constants; an invalid literal is a runtime `preconditionFailure`.
- **CSV is opt-in.** Enable the `CSV` package trait to get `CSV.parseRows` /
  `CSV.serializeRows` (plus `parseRecords` for header-keyed rows). Pass `delimiter: .semicolon`,
  `.tab`, `.pipe`, or `CSV.Delimiter("~")` for other separators; the delimiter must be ASCII.
- **SwiftData APIs are a default trait.** `ModelContainer.make`, `SwiftDataSyncStore`,
  `SwiftDataBackgroundSyncStore`, `SyncEngine(modelContainer:)`, and `SyncMetadata` need the
  `SwiftData` trait, which is on unless the dependency lists `traits:`. `SyncEngine`,
  `SyncResourceAdapter`, and `SyncStore` are always available. Listing traits replaces the defaults, so write
  `traits: [.defaults, "CSV"]`, not `traits: ["CSV"]`, to keep them. `traits: []` drops them.
- **Speech sessions don't configure `AVAudioSession`.** On iOS, activate `.playAndRecord` (or
  `.playback` for speech only) yourself before `start(_:)` / `speak(_:)`.
- **Don't bias recognition when grading.** Non-empty `contextualStrings` make the recognizer hear
  the expected sentence; `TranscriptAlignment` measures intelligibility, not phoneme accuracy.
- **`SpeechRecognitionSession.start` throws `.modelNotInstalled`** until
  `SpeechModelAssets.install(for:)` has run for that locale.
- **`Locale.identifier(language:country:)` uses a curated subset.** The `Language` and `Country`
  enums don't cover every ISO code.

## Testing

For fake clocks, `LoadingState` assertions, and SwiftData or sync fixtures, see the
`swiftcommons-testing` skill.

Full API docs: https://maniramezan.github.io/SwiftCommons/documentation/swiftcommons
