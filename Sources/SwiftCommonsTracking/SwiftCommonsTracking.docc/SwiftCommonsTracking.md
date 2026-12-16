# ``SwiftCommonsTracking``

Typed, scoped interaction values and an appearance-scoped exposure ledger.

## Overview

Build a ``TrackingScope`` from a string-backed identifier, enter containers, and capture a
component. Inner attributes override outer ones; a new container replaces the inherited
container position. Invalid identifiers or more than three container segments produce invalid
values rather than trapping. A sink receives ``TrackingEvent`` values; transport and any
interpretation of attributes belong to the consumer.

``ExposureKey`` combines the location and an immutable caller-provided identity. Positions
and attributes are deliberately excluded, so reordering or attribute changes do not create
a new exposure. Reset ``ExposureLedger`` when a new appearance begins.

## Topics

### Scope and events

- ``TrackingValue``
- ``TrackingScope``
- ``TrackedElement``
- ``TrackingEvent``
- ``TrackingSink``
- ``OrderedTrackingSink``
- ``TrackingIDRules``

### Exposure

- ``ExposurePolicy``
- ``ExposureKey``
- ``ExposureLedger``
