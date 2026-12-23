![MMTToolForDevice](Resources/MMTToolForDevice.png)

# MMTToolForDevice

[![GitHub tag](https://img.shields.io/github/v/tag/NealWills/MMTToolForDevice)](https://github.com/NealWills/MMTToolForDevice/tags)
[![SDK Tests](https://github.com/NealWills/MMTToolForDevice/actions/workflows/tests.yml/badge.svg?event=push)](https://github.com/NealWills/MMTToolForDevice/actions/workflows/tests.yml)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-orange.svg)](https://swift.org/package-manager/)
[![Swift](https://img.shields.io/badge/Swift-5.5-orange.svg?style=flat)](https://swift.org)
[![Platforms](https://img.shields.io/badge/platforms-iOS%2013%20%7C%20macOS%2013.1-blue.svg?style=flat)](Package.swift)
[![License](https://img.shields.io/github/license/NealWills/MMTToolForDevice.svg)](LICENSE)

A lightweight, dependency-free Swift library for identifying the iOS device your
app is running on. `MMTToolForDevice` maps the hardware machine identifier
(e.g. `"iPhone16,1"`) to a readable model, screen size and device type, and stays
up to date with the latest iPhone, iPad and iPod touch models.

## Features

- 🍎 Readable device model — turn `"iPhone16,1"` into `MMTToolForDeviceDevice.version() == .iPhone15Pro`
- 📐 Screen size — a `Comparable` `MMTToolForDeviceSize` enum (3.5" through 13", plus the foldable iPhone Duo)
- 📱 Device type — `iPhone` / `iPad` / `iPod` / `simulator`
- 🧭 Interface orientation — scene rotation callbacks with an SDK-owned enum
- 🖥️ Live screen state — brightness, capture state, display mode and reference
  mode (iOS 16+) cached and pushed through optional delegate callbacks
- 🔄 Always-current model — resize, rotation, hinge and screen events write back
  into the shared device model, not just a configuration-time snapshot
- 🧪 Simulator family — identify iPhone, iPad, and iPod simulators
- 🏝️ Convenience helpers — `isPhone()`, `isPad()`, `isPod()`, `isSimulator()`, `isRetina()`, `hasDynamicIsland`
- 🔌 No dependencies, pure Swift, `#if os(iOS)` guarded

## Requirements

- iOS 13.0+ (macOS 13.1+ through Swift Package Manager)
- Swift 5.5+
- Xcode 14 or later

## Installation

### Swift Package Manager

Add the package in Xcode via **File > Add Package Dependencies...** and enter:

```
https://github.com/NealWills/MMTToolForDevice.git
```

Or declare it in your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/NealWills/MMTToolForDevice.git", from: "1.0.8")
]
```

### CocoaPods

CocoaPods Trunk became read-only on December 2, 2026 and no longer accepts new
podspecs, so the latest version available through CocoaPods remains 0.9.4.
Existing installations keep working:

```ruby
pod 'MMTToolForDevice'
```

Newer tags can still be consumed directly from Git:

```ruby
pod 'MMTToolForDevice', :git => 'https://github.com/NealWills/MMTToolForDevice.git', :tag => '1.0.8'
```

## Usage

```swift
import MMTToolForDevice

// SDK release version and capabilities (iOS)
MMTToolForDevice.sdkVersion() // "1.0.8"
MMTToolForDevice.describe()

// Raw hardware identifier, e.g. "iPhone16,1"
MMTToolForDeviceDevice.getDeviceCode()

// Readable model, e.g. .iPhone15Pro
MMTToolForDeviceDevice.version()

// Screen size, e.g. .screen6_1Inch
MMTToolForDeviceDevice.size()

// Device type, e.g. .iPhone
MMTToolForDeviceDevice.type()
```

The module name has not changed. When migrating from the unprefixed API, use
`MMTToolForDeviceDevice`, `MMTToolForDeviceType`, `MMTToolForDeviceVersion`,
`MMTToolForDeviceSize`, and the prefixed window types below. No old type aliases
are provided; method names and enum cases are unchanged.

### iOS device information

Call `MMTToolForDevice.configDevice(windowScene: windowScene)` on the main
actor to get the device type, model, simulator status, and the current screen
and window values. `screenSize` is the full-display size in points,
portrait-normalized (width ≤ height), so it does not change with interface
rotation. `windowSize` is the supplied window's bounds size exactly as UIKit
reports it, or `nil` without a window. With a window scene the model also
carries `screenScale`, `brightness`, `isCaptured`, and
`referenceDisplayModeStatus` — a public mirror of UIKit's iOS 16+ enum
(`MMTToolForDeviceReferenceDisplayModeStatus`), `nil` below iOS 16.
`interfaceOrientation` reports the scene's current direction as
`MMTToolForDeviceWindowInterfaceOrientation`, `.unknown` when unavailable.
Omit the scene to read device information without screen values or a known
orientation.

The returned model is the shared, always-current instance: resize, rotation,
hinge and screen notifications write their new values back into it, so reading
it later yields the latest state rather than a configuration-time snapshot.
Only the most recent `configDevice` result is kept live; instances returned by
earlier calls are not updated. Screen values require a configured window scene,
and `windowSize`/orientation updates require an active monitor for the window.

The model also exposes `iphoneDuoFoldStatus` and the matching `hingeStatus`
alias. Their initial value is `.fullyOpen` (`.full` is a convenience alias),
and non-iPhone-Duo devices keep this value. Pass both `windowScene` and `window`
to `configDevice(windowScene:window:)` so iPhone Duo hinge observation starts
from the exact window instead of waiting for its scene window list.

### Window size monitoring (iOS / macOS)

Call the public API with a `UIWindow` (iOS) or `NSWindow` (macOS).
The library creates and retains one monitor per window, starts observation
automatically, and shares it across weak delegates. All APIs and callbacks run
on the main actor. No monitor property or explicit `start()` is needed.

```swift
MMTToolForDevice.addDelegate(self, window: window)
MMTToolForDevice.addDelegate(layoutController, window: window)

// Optional early removal, without affecting other listeners:
MMTToolForDevice.removeDelegate(self, window: window)
```

Conform to `MMTToolForDeviceWindowSizeMonitorDelegate` and implement all four
resize methods:

```swift
func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didBeginResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {}
func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didResize size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {}
func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didEndResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {}
func windowSizeMonitor(_ monitor: MMTToolForDeviceWindowSizeMonitor, didCancelResizing size: CGSize, screenSize: CGSize, deviceType: MMTToolForDeviceVersion, rotate: MMTToolForDeviceWindowInterfaceOrientation) {}
```

These signatures replace the old size-only callbacks; update all four delegate
implementations. `screenSize` is the portrait-normalized full-screen size at
dispatch (`.zero` when the screen is unavailable). `deviceType` is a **model
version**, not `MMTToolForDeviceType`: it reports the physical device model, the
Mac model, or a simulator category such as `.simulatorIphoneDuo`. Simulator
classification uses the monitored scene's full-screen dimensions, never its
resizable window size, and falls back to `.simulator` without a scene or a
recognized category.

`rotate` is read from the monitored window's current scene at each callback,
including end and cancellation. It is `.unknown` without a scene, when the
orientation is unavailable, or on macOS. Every delegate receiving an event gets
the same values. Each resize event also writes the new window size back into
the shared model's `windowSize`, and rotation updates write back
`interfaceOrientation`, keeping the model current.

On iOS, optionally implement the interface-rotation callback on the same delegate:

```swift
func windowSizeMonitor(
    _ monitor: MMTToolForDeviceWindowSizeMonitor,
    didRotateFrom from: MMTToolForDeviceWindowInterfaceOrientation,
    to: MMTToolForDeviceWindowInterfaceOrientation,
    size: CGSize,
    screenSize: CGSize,
    hingeStatus: MMTToolForDeviceHingeStatus
) {
    // Use the completed rotation's direction, window size and full screen size in points.
}
```

This single callback has a default empty implementation and replaces both
`didRotateTo` and the old `didRotateFrom:to:` signature. If a UIKit transition
coordinator is active, the monitor waits for its completion before reading
`window.bounds.size`; otherwise it reads the size after laying out the window.
`size` is not the fixed screen size or the last cached resize sample.
`screenSize` is the full screen size, portrait-normalized, or `.zero` when the
window has no scene.
`hingeStatus` is the latest known hinge state when the rotation completes.
Non-iPhone-Duo devices report `.fullyOpen`; iPhone Duo also temporarily reports
`.fullyOpen` until its first known hinge update (or if hinge data is unavailable).
Interrupted rotations are discarded on suspension or stop. Orientation updates
during an active transition are coalesced into its final `from`/`to` pair.

Query the current interface direction at any time on the main actor:

```swift
let orientation = MMTToolForDevice.currentInterfaceOrientation(window: window)
```

This reads the supplied window's scene directly, without requiring registration,
emitting callbacks, or changing the shared model. It returns `.unknown`
if the window has no scene or the scene orientation is unavailable.

The SDK converts UIKit's orientation to `MMTToolForDeviceWindowInterfaceOrientation`.
Delegates that only listen for resize events do not need to implement this
behavior. The callback reports changes to the monitored window scene's **interface**
orientation, not physical device orientation. A 180-degree rotation is reported
even when the window size stays the same; resizing alone or turning a device
whose interface remains locked does not trigger it. Registration emits no initial
rotation event; read `configDevice(windowScene:).interfaceOrientation` for the
initial direction. `.unknown` orientations are ignored by the monitor.

Register after the window is connected to its scene. iOS 16+ observes the scene's
geometry changes; iOS 13-15 samples its interface orientation at 10 Hz while
monitoring is active. Rotation callbacks run on the main actor and share the
resize monitor's weak delegates, removal, stop, and suspension behavior.
Reactivation refreshes the orientation baseline without reporting background
rotations. The rotation callback and query are unavailable on macOS.

On iPhone Duo, optionally observe folding and unfolding with a separate callback:

```swift
func windowSizeMonitor(
    _ monitor: MMTToolForDeviceWindowSizeMonitor,
    didChangeHingeFrom from: MMTToolForDeviceHingeStatus,
    to: MMTToolForDeviceHingeStatus,
    size: CGSize,
    screenSize: CGSize,
    rotate: MMTToolForDeviceWindowInterfaceOrientation
) {
    // Use the hinge transition, window size and full screen size at the time of the update.
}
```

This callback uses `UIHingeInteraction` (build with Xcode 27.1+ and run on
iOS 27.1+). It reports transitions between `.closed`, `.partiallyOpen`, and
`.fullyOpen`. The first known status establishes a baseline; unknown statuses,
unavailable hinge data, and repeated statuses don't emit events. `size` is the
current `window.bounds.size` in points, not the eventual size after a resize
animation. `screenSize` is the full screen size, portrait-normalized, or `.zero`
without a scene. Hinge updates use the window's UIKit view hierarchy and are
independent of resize and rotation events. `rotate` is sampled directly from the
window scene at dispatch, or `.unknown` without a scene or known orientation;
it does not emit a rotation callback. Existing delegates can omit this
callback. The Example's Live Window card shows the latest transition.

Use the optional initial-status callback to receive UIKit's first known
hinge state after monitoring starts:

```swift
func windowSizeMonitor(
    _ monitor: MMTToolForDeviceWindowSizeMonitor,
    didObserveInitialHingeStatus status: MMTToolForDeviceHingeStatus
) {
    // The shared device model and model.hingeStatus are already updated.
}
```

### Screen change callbacks (iOS)

The same delegate optionally receives UIScreen changes. Registration reuses
`MMTToolForDevice.addDelegate(_:window:)` — no separate registration API — and
all four methods have default empty implementations:

```swift
func screenDidChangeBrightness(_ brightness: CGFloat) {}
func screenDidChangeMode(bounds: CGRect, scale: CGFloat) {}
func screenDidChangeCaptured(_ isCaptured: Bool) {}
func screenDidChangeReferenceDisplayModeStatus(_ status: MMTToolForDeviceReferenceDisplayModeStatus) {}
```

Screen events are global, not tied to the monitored window: any registered
delegate receives them while a window scene has been configured through
`configDevice`. Callbacks run on the main actor after the internal screen cache
and the shared model have been updated, so reading the model inside a callback
yields the new value. `screenDidChangeMode` reports the portrait-normalized
screen bounds and the rendering scale; `screenDidChangeReferenceDisplayModeStatus`
is only delivered on iOS 16.0+. Removing the delegate from any window also
unregisters it from screen events.

On simulators the brightness value is fixed and recording can be toggled from
the simulator status bar, which exercises the capture callback; reference mode
reports `.notSupported`.

Released delegates disappear automatically; no `deinit` removal or async capture
of `self` is needed. Each event uses a snapshot, so a delegate removed during a
callback may still receive that event, but not subsequent ones. Callback order
is unspecified. Repeated registration of the same object is ignored.
Removing the last delegate stops observation and drops the library's monitor
reference. If delegates are released without removal, the next observation
event for that monitor stops it. The internal registry holds monitors, not
windows. Released-window entries are pruned on the next registration change
or when their monitor next handles an observation event. Registration emits no
initial resize event. Advanced callers may still manage a `MMTToolForDeviceWindowSizeMonitor`
directly.

`size.width` and `size.height` are in points: window bounds on iOS, the window's
content rectangle (excluding standard window chrome) on macOS, not safe-area
dimensions. Resize events update the shared model's `windowSize`; screen values
are updated by the screen change callbacks instead.

- The first changed size emits **begin**; later distinct sizes emit **resize**.
- **End** means no observed size changes for 250 ms, not a confirmed pointer release.
  Pausing while holding a resize handle can end a session; moving again begins another.
- **Cancel** means an active session was interrupted by `stop()`, scene/app
  deactivation, scene disconnection, or window closure. It does not roll back
  the window size or detect an OS drag-cancel gesture.
- Rotation and programmatic resizing are also reported. Moving a window without
  changing its size emits nothing. Separate windows have separate sessions.
- Deactivation suspends reporting; activation refreshes the baseline and resumes.
  Explicit `stop()`, scene disconnection, and window closure stop observation.
  Retain the monitor and call `stop()` before releasing it if a cancel callback is needed.

UIKit observation uses a transparent, noninteractive autoresizing subview;
AppKit uses window notifications. Neither replaces your window/scene delegate.
The Example dashboard shows the device version, type, and the model's screen
values — `screenWidth`/`screenHeight` (from the portrait-normalized `screenSize`),
`screenScale`, `windowSize`, `brightness`, `isCaptured`, and
`referenceDisplayModeStatus` — alongside the live window size and interface
orientation. The screen rows refresh live from the screen change callbacks and
resize events, demonstrating the always-current model. The layout is compact
enough to fit one screen on iPad and landscape iPhone; narrow portrait stacks
the cards and scrolls. On simulators it also
shows the scene-specific **Simulator version**, such as `simulatorIphoneDuo`;
the regular **Version** and **Type** both show `simulator`. The Live Window card
shows the scene delegate's latest rotation and hinge events. The Listener Debugger
shows both delegates' counts and resize details, plus the secondary observer's
latest rotation and hinge events. Both delegates log each event and its payload
to the Xcode console, tagged `Scene delegate` or `Secondary observer`.
Remove/re-add or release/recreate the secondary observer to compare delivery.

To test interface rotation with Appium, build/install the Example on an iPhone
simulator, disable rotation lock, and start in portrait. With a local Appium
server and its XCUITest driver running:

```sh
SIMULATOR_UDID=<booted-iPhone-UDID> node Example/Tests/MMTToolForDeviceWindowMonitorAppium.mjs --rotation
```

The script switches from portrait to both landscape orientations and back,
including a 180-degree rotation between landscape orientations. Each change
must produce exactly one callback with the correct direction. Repeating
portrait must produce no new callback, and the device information must stay
unchanged.

On an already booted iPhone Duo, use `--duo` instead of `--rotation` to check
that both Example delegates show the same resize, rotation, and hinge event payloads.
This requires an XCUITest driver with simulated hinge angle commands.

To run the real-window Appium checks, build/install the Example, open it in a
floating window on an iPad simulator, and keep the bottom-right resize handle
visible. With Appium's XCUITest driver installed and a local Appium server running:

```sh
SIMULATOR_UDID=<booted-iPad-UDID> node Example/Tests/MMTToolForDeviceWindowMonitorAppium.mjs
```

The script drags the system resize handle and checks both delegates' dimensions
and event counts, removal/re-registration, and weak deallocation. It leaves the
app running and does not reset its data. `APPIUM_URL` can override the default
`http://127.0.0.1:4723` endpoint.
If the simulator reports stale system-control coordinates, supply
`RESIZE_HANDLE_X` and `RESIZE_HANDLE_Y` from the visible bottom-right corner
(screen points, not screenshot pixels). The script tracks that corner as the
window changes size. Do not manually move/resize the window during the test.

### Simulator versions

On simulators only, `MMTToolForDevice.configDevice(windowScene:)` selects a
`simulatorIphone...Inch` or `simulatorIpad...Inch` version using the scene's
full-screen point dimensions. The simulator model identifier determines the
iPhone/iPad family, falling back to the device idiom when unavailable; this also
supports iPhone-only apps running on iPad simulators. Without a scene, the
version remains `.simulator`. The type remains `.simulator` and `isSimulator`
remains `true`.

Read `model.simulatorFamily` to distinguish `.iPhone`, `.iPad`, `.iPod`, and
`.unknown` without inspecting the version. This works without a window scene
and even when the screen dimensions are unrecognized. The value is `nil` on
physical devices and macOS.
Real-device and macOS identification are unchanged, and the legacy
`MMTToolForDeviceDevice.version()` continues to return `.simulator` on simulators.

#### iPhone

With a scene, the iPhone Duo (`iPhone19,4`) reports `.simulatorIphoneDuo`
regardless of its folded or unfolded screen dimensions. Size-based categories
below apply to other iPhones; unmatched sizes fall back to `.simulator`.

| Portrait width x height (pt)      | Version                     |
| --------------------------------- | --------------------------- |
| 320 x 568                         | `.simulatorIphone4_0Inch` |
| 375 x 667                         | `.simulatorIphone4_7Inch` |
| 414 x 736                         | `.simulatorIphone5_5Inch` |
| 375 x 812                         | `.simulatorIphone5_8Inch` |
| 390 x 844 / 393 x 852 / 414 x 896 | `.simulatorIphone6_1Inch` |
| 402 x 874                         | `.simulatorIphone6_3Inch` |
| 420 x 912                         | `.simulatorIphone6_5Inch` |
| 428 x 926 / 430 x 932             | `.simulatorIphone6_7Inch` |
| 440 x 956                         | `.simulatorIphone6_9Inch` |

The table uses representative sizes, not exact model identification: 375 x 812
uses 5.8 inches for both 5.4- and 5.8-inch models, and 414 x 896 uses 6.1 inches
for both 6.1- and 6.5-inch models.

#### iPad

| Portrait width x height (pt) | Version                                                              |
| ---------------------------- | -------------------------------------------------------------------- |
| 768 x 1024                   | `.simulatorIpad9_7Inch` (7.9-inch mini: `.simulatorIpad7_9Inch`) |
| 744 x 1133                   | `.simulatorIpad8_3Inch`                                            |
| 810 x 1080                   | `.simulatorIpad10_2Inch`                                           |
| 834 x 1112                   | `.simulatorIpad10_5Inch`                                           |
| 820 x 1180                   | `.simulatorIpad10_9Inch` (11-inch Air: `.simulatorIpad11Inch`)   |
| 834 x 1194 / 834 x 1210      | `.simulatorIpad11Inch`                                             |
| 1024 x 1366                  | `.simulatorIpad12_9Inch` (13-inch Air: `.simulatorIpad13Inch`)   |
| 1032 x 1376                  | `.simulatorIpad13Inch`                                             |

For shared iPad dimensions, `SIMULATOR_MODEL_IDENTIFIER` distinguishes known
mini and Air models. Missing or unrecognized identifiers use the representative
size listed first. Classification is internal to
[MMTToolForDeviceSimulatorDeviceVersion.swift](MMTToolForDevice/Classes/MMTToolForDeviceSimulatorDeviceVersion.swift)
and does not use `UIScreen.main` or window dimensions.

### macOS device information

When building the Swift sources for macOS, call
`MMTToolForDevice.configDevice(screen: screen)` on the main actor. Pass the
`NSScreen` you want to measure, or omit it to look up the Mac model without a
display. The returned model contains full-display dimensions in points when a
screen is supplied, plus the Mac family (`type`) and model (`version`) based on
`hw.model`. The internal lookup lives in
[MMTToolForDeviceMacDeviceIdentity.swift](MMTToolForDevice/Classes/MMTToolForDeviceMacDeviceIdentity.swift).
Unmapped models return `.unknown` for `version`; some older
identifiers still provide a known family. See
[Apple&#39;s model identifier reference](https://support.apple.com/en-us/102767).
On macOS, `isMac` is `true` even for an unmapped model, while `isPhone`,
`isPhoneDuo`, `isPod`, and `isPad` are all `false`.
The CocoaPods spec still declares iOS only.

### Convenience helpers

```swift
MMTToolForDeviceDevice.isPhone()          // true on iPhone
MMTToolForDeviceDevice.isPhoneDuo()       // true on iPhone Duo hardware or simulator
MMTToolForDeviceDevice.isPad()            // true on iPad
MMTToolForDeviceDevice.isPod()            // true on iPod touch
MMTToolForDeviceDevice.isSimulator()      // true on the Simulator
MMTToolForDeviceDevice.isRetina()         // true on Retina displays
MMTToolForDeviceDevice.hasDynamicIsland   // true on models with a Dynamic Island
```

### Comparing screen sizes

`MMTToolForDeviceSize` conforms to `Comparable`, so you can compare sizes with the standard
operators:

```swift
if MMTToolForDeviceDevice.size() > .screen4_7Inch {
    // The screen is larger than a 4.7-inch iPhone
}
```

## Supported devices

- **iPhone** — 2G through iPhone 17 series, including the e-series (SE, 16e, 17e)
  and the foldable **iPhone Duo**
- **iPad** — all iPad, iPad mini, iPad Air and iPad Pro generations up to
  iPad Pro (M5) and iPad Air (M4)
- **iPod touch** — 1st through 7th generation
- **Simulator**

Unknown identifiers return `.unknown` / `.unknownSize` instead of crashing.

## Example

To run the example project, clone the repository and run `pod install` from the
`Example` directory first. Open `Example/MMTToolForDevice.xcworkspace` and run
the `MMTToolForDevice-Example` scheme. The sample passes its window scene to
`configDevice(windowScene:)` and displays the returned device information,
including `isPhone`, `isPhoneDuo`, `isPod`, `isPad`, and `isMac`.

## Testing

The shared [Swift Testing suite](Example/Tests/MMTToolForDeviceTests.swift) uses
`@Test`, `#expect`, `#require`, and parameterized cases. Running tests requires
Xcode 16+ / Swift 6; the SDK's minimum deployment targets are unchanged.
No external testing dependency is required. Tests touching windows and the
process-wide delegate registry run serially on the main actor.

The [SDK Tests workflow](.github/workflows/tests.yml) runs the SwiftPM tests on
macOS and the Example tests on a single iPad simulator. The iOS job installs
the runtime for the runner's Xcode if it is missing, then reuses or creates an
iPad (A16) and runs the tests by simulator UDID. CI runs the tests only when a
new tag is pushed to GitHub and the tagged commit contains this workflow.
Creating a tag locally or pushing a branch does not run CI. Check the
[Actions runs](https://github.com/NealWills/MMTToolForDevice/actions/workflows/tests.yml)
for a specific tag's result.

### macOS

Run from the repository root in a logged-in desktop session (the window and
screen tests use AppKit):

```sh
swift test
```

### iOS

Run the `MMTToolForDevice-Example` scheme's tests in Xcode, or use an **already
booted** iOS simulator with an iOS 17+ runtime supported by your Xcode:

```sh
SIMULATOR_UDID=<existing-simulator-UDID>
xcodebuild test \
  -workspace Example/MMTToolForDevice.xcworkspace \
  -scheme MMTToolForDevice-Example \
  -destination "platform=iOS Simulator,id=$SIMULATOR_UDID" \
  -parallel-testing-enabled NO \
  -maximum-concurrent-test-simulator-destinations 1 \
  IPHONEOS_DEPLOYMENT_TARGET=17.0
```

The deployment override is for the local test build, not the published SDK.
The Example provides a real window-scene host for configuration and live-query
tests. SwiftPM also includes the suite; host-scene integration tests are excluded
from that entry point, because a package test runner does not provide the Example's
scene.

Covered behavior includes:

- Representative iPhone/iPad/iPod and Mac model mappings, aliases, and family
  fallbacks; screen-size/model/scale decisions and Dynamic Island classification.
- All simulator size categories, both orientations, shared iPad dimensions,
  identifier/idiom precedence, and unknown or missing input.
- Window resize begin/update/end/cancel, debounce, duplicate samples, independent
  windows, suspension/resumption, weak delegates, registration, and teardown.
- Rotation baseline, old/new callbacks, ordering, duplicate/unknown suppression,
  removal during callbacks, and querying direction without side effects.
- Scene configuration, fixed display dimensions, and macOS window-close handling.

The real scene-rotation integration test is explicitly **opt-in**: enable
`MMT_TEST_SCENE_ROTATION=1` in the scheme's test environment only when the app is
foreground and full-screen and the OS permits geometry requests. It is reported
as skipped by default, not counted as a passing rotation test. Floating iPad
windows can reject these requests. The deterministic rotation unit tests always
run; the Appium checks documented above remain available for end-to-end testing.

These are behavior tests, not a claim of 100% coverage or verification of every
hardware identifier. They do not replace validation on physical devices or
older supported OS versions.

## Author

NealWills, nealwills93@gmail.com

## License

MMTToolForDevice is available under the MIT license. See the [LICENSE](LICENSE) file for more info.
