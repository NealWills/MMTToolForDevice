# Changelog

## 1.0.10 - 2026-12-23

### Updated

- Bump the SwiftPM tools version from 5.5 to 5.7, silencing the
  `spm.old-tools-version` warning. Resolving the package now requires a
  Swift 5.7+ toolchain (Xcode 14+); deployment targets and the Swift 5
  language mode are unchanged.

## 1.0.9 - 2026-12-23

### Breaking changes

- Add a required `screenSize: CGSize` parameter to the rotation
  (`didRotateFrom:to:size:screenSize:hingeStatus:`) and hinge
  (`didChangeHingeFrom:to:size:screenSize:rotate:`) callbacks, matching the
  resize callbacks: the full screen size, portrait-normalized on iOS, `.zero`
  when the window has no scene. Update existing delegate implementations.
- Move `sdkVersion()` and `describe()` from `MMTToolForDeviceDevice` to
  `MMTToolForDevice`. They are now available on macOS too; no compatibility
  aliases are provided.

## 1.0.8 - 2026-12-23

### Fixed

- Fix the macOS SwiftPM resize lifecycle test: a window without an iOS scene
  still sits on a macOS screen, so the reported full screen size is the
  window's screen frame size, not `.zero`.

## 1.0.7 - 2026-12-23

### Added

- Add a GitHub tag version badge to the README.
- Expand unit tests covering screen state caching, screen change callbacks,
  live model write-back and thread-safe model reads.

### Fixed

- Sync the Example Podfile.lock with the released podspec so CI
  deployment-mode `pod install` passes.

## 1.0.6 - 2026-12-23

### Added

- Cache UIScreen brightness, rendering scale, capture state and reference
  display mode status, refreshed by their system notifications.
- Add four optional screen change callbacks to
  `MMTToolForDeviceWindowSizeMonitorDelegate` (`screenDidChangeBrightness`,
  `screenDidChangeMode`, `screenDidChangeCaptured`,
  `screenDidChangeReferenceDisplayModeStatus`), registered through the existing
  `addDelegate(_:window:)`. Screen events are global, not per window.
- Publish `MMTToolForDeviceReferenceDisplayModeStatus`, a mirror of UIKit's
  iOS 16+ enum readable on every supported version (`nil` below iOS 16).
- Expose `screenScale`, `brightness`, `isCaptured`,
  `referenceDisplayModeStatus` and `windowSize` on the device model.
- Protect every device model property with a per-instance serial queue so
  reads from any thread are safe while writes stay on the main actor.
- Example: show the new screen values with live refresh in a compact
  one-screen dashboard layout.

### Breaking changes

- Replace `screenWidth`/`screenHeight` with `screenSize: CGSize?`,
  portrait-normalized; `windowSize` reports the window bounds as UIKit
  reports them.
- Add a required `screenSize: CGSize` parameter to all four window resize
  delegate callbacks. Update existing delegate implementations.
- The shared device model is now always current: resize, rotation, hinge and
  screen events write back into the latest `configDevice` instance instead of
  leaving a configuration-time snapshot.

### Fixed

- Fix the Example dashboard freezing during iPad live window resize by
  disabling automatic scroll view content inset adjustment.
- Restore the SwiftPM macOS build by guarding the iOS-only screen tool with
  `#if os(iOS)`.

## 1.0.5 - 2026-12-10

### Added

- Expose `isPhone`, `isPhoneDuo`, `isPod`, `isPad`, and `isMac` in configured
  device snapshots and show them in the Example dashboard.
- Add `MMTToolForDeviceDevice.isPhoneDuo()` for physical devices and simulators.

## 1.0.4 - 2026-12-09

### Fixed

- Preserve and synchronize iPhone Duo hinge state across device snapshots.
- Report UIKit's first known hinge status through
  `didObserveInitialHingeStatus`, including for delegates registered after the
  monitor has already received the initial state.
- Accept an exact `window` in `configDevice(windowScene:window:)` and ensure the
  scene window is monitored before the initial device snapshot is displayed.

## 1.0.3 - 2026-12-09

### Fixed

- Preserve a known iPhone Duo hinge state when `configDevice(windowScene:)`
  creates a new device snapshot.
- Keep window monitor hinge status synchronized with the shared device model.

### Updated

- Add Swift Package Manager, Swift, and platform badges to the README.

## 1.0.1 - 2026-12-08

### Added

- Recognize the iPhone Duo simulator as `.simulatorIphoneDuo`.
- Add the optional `windowSizeMonitor(_:didChangeHingeFrom:to:size:rotate:)` delegate
  callback for iPhone Duo hinge transitions on iOS 27.1 and later.
- Show device and screen information, resize events, rotations, and hinge changes
  in the Example dashboard, with separate logs for both delegates.

### Breaking changes

- Add required `deviceType: MMTToolForDeviceVersion` and
  `rotate: MMTToolForDeviceWindowInterfaceOrientation` parameters to all four
  window resize delegate callbacks. Update existing delegate implementations.
- Expose the interface-orientation enum on macOS, where resize callbacks report
  `.unknown`. Rotation-specific callbacks remain iOS-only.
- Replace both rotation callbacks with `windowSizeMonitor(_:didRotateFrom:to:size:hingeStatus:)`,
  reporting the previous direction, new direction, and latest window size after
  the active UIKit transition completes.
- Include the current hinge state in rotation callbacks (`.fullyOpen` on non-Duo
  devices and until a known hinge state is available on Duo). Hinge callbacks
  now include the current scene orientation as `rotate`. Update existing
  implementations of both callbacks to use the new signatures.

## 1.0.0

### Added

- Add the optional `windowSizeMonitor(_:didRotateFrom:to:)` delegate callback
  with both the previous and new interface orientations.
- Add `MMTToolForDevice.currentInterfaceOrientation(window:)` to query a
  window scene's current direction without registering a delegate or emitting
  callbacks.

### Compatibility

- Keep the existing `didRotateTo` callback and its behavior unchanged.
- Continue supporting iOS 13+ and macOS 13.1+ through Swift Package Manager.
  Interface orientation APIs remain iOS-only.

## 0.9.8

### Breaking changes

- Prefix the public SDK types with `MMTToolForDevice`. No compatibility aliases
  for the old unprefixed type names are provided.

### Added

- Report window-scene interface orientation changes using
  `MMTToolForDeviceWindowInterfaceOrientation`.
- Include the current scene interface orientation in
  `MMTToolForDevice.configDevice(windowScene:)` results.
- Add `simulatorFamily` to distinguish iPhone, iPad, iPod, and unknown simulator
  families independently of screen-size classification.
- Expose the SDK release version and description through `sdkVersion()` and
  `describe()` on `MMTToolForDeviceDevice`.
- Refresh the Example app with a device dashboard and listener debugger.

### Updated

- Expand the device reference list and document simulator-family and
  orientation behavior.
- Preserve iOS 13+ support for window orientation monitoring.
