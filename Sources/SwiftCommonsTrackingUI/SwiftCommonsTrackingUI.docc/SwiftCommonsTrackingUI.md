# ``SwiftCommonsTrackingUI``

SwiftUI scope propagation and continuous visibility measurement.

## Overview

Install `trackingSink(_:)` and apply `trackingScreen(_:exposurePaused:policy:)` to a
concrete screen root. Apply `trackingContainer(_:position:attributes:tracksExposure:identity:)`
to enter a container. Descendants read ``Tracker`` from `EnvironmentValues.tracker`;
capture a component and apply `trackingExposure(_:identity:source:isEnabled:)` to its view. Set `isEnabled` to false for inactive items in a stack. Re-enabling starts a fresh dwell without resetting the exposure ledger.

The default visibility source intersects geometry with the screen and the nearest horizontal and
vertical scroll viewports, and also checks SwiftUI's scroll visibility signal. The latter helps
detect additional clipped ancestors, but can report visible when each axis independently exceeds
the threshold and their combined area does not. Geometry corrects that case. Arbitrary custom clips
and combined clipping by multiple same-axis ancestors cannot be fully resolved by these APIs.
Use ``ExposureSource/presence``
for content whose presence defines visibility. The default policy requires 50% visibility for
500 milliseconds continuously. Backgrounding or setting `exposurePaused` cancels the dwell;
the consumer must set `exposurePaused` while a sheet or dialog covers the screen. A separately
presented screen installs its own screen scope. Taps do not imply exposure.

A modifier's environment is available to descendant view structs, not to closures in the same
body. In that case, derive a child tracker with ``Tracker/container(_:position:attributes:)``
and capture its component by value. Use immutable, thread-safe identity values; attributes and
positions do not affect deduplication. Exposure events snapshot the latest element at emission.

Tests can override `EnvironmentValues.trackingClock` with a `Clock<Duration>` and advance it
after a dwell registers.

## Topics

### Tracking

- ``Tracker``
- ``ExposureSource``
