![MMTToolForDevice](Resources/MMTToolForDevice.png)

# MMTToolForDevice

[![Version](https://img.shields.io/cocoapods/v/MMTToolForDevice.svg?style=flat)](https://cocoapods.org/pods/MMTToolForDevice)
[![License](https://img.shields.io/cocoapods/l/MMTToolForDevice.svg?style=flat)](https://cocoapods.org/pods/MMTToolForDevice)
[![Platform](https://img.shields.io/cocoapods/p/MMTToolForDevice.svg?style=flat)](https://cocoapods.org/pods/MMTToolForDevice)
[![Swift](https://img.shields.io/badge/Swift-5.0-orange.svg?style=flat)](https://swift.org)

A lightweight, dependency-free Swift library for identifying the iOS device your
app is running on. `MMTToolForDevice` maps the hardware machine identifier
(e.g. `"iPhone16,1"`) to a readable model, screen size and device type, and stays
up to date with the latest iPhone, iPad and iPod touch models.

## Features

- 🍎 Readable device model — turn `"iPhone16,1"` into `Device.version() == .iPhone15Pro`
- 📐 Screen size — a `Comparable` `Size` enum (3.5" through 13", plus the foldable iPhone Duo)
- 📱 Device type — `iPhone` / `iPad` / `iPod` / `simulator`
- 🏝️ Convenience helpers — `isPhone()`, `isPad()`, `isPod()`, `isSimulator()`, `isRetina()`, `hasDynamicIsland`
- 🔌 No dependencies, pure Swift, `#if os(iOS)` guarded

## Requirements

- iOS 15.0+
- Swift 5.0+
- Xcode 13 or later

## Installation

MMTToolForDevice is available through [CocoaPods](https://cocoapods.org). Add the
following line to your `Podfile`:

```ruby
pod 'MMTToolForDevice'
```

Then run:

```bash
pod install
```

## Usage

```swift
import MMTToolForDevice

// Raw hardware identifier, e.g. "iPhone16,1"
Device.getDeviceCode()

// Readable model, e.g. .iPhone15Pro
Device.version()

// Screen size, e.g. .screen6_1Inch
Device.size()

// Device type, e.g. .iPhone
Device.type()
```

### iOS device information

Call `MMTToolForDevice.configDevice(windowScene: windowScene)` on the main
actor to get the device type, model, simulator status, and full-display width
and height in points. The dimensions use the screen's fixed coordinate space,
so they do not represent the window size or change with interface rotation.
Omit the scene to read device information without screen dimensions.

### Simulator versions

On simulators only, `MMTToolForDevice.configDevice(windowScene:)` selects a
`simulatorIphone...Inch` or `simulatorIpad...Inch` version using the scene's
full-screen point dimensions. The simulator model identifier determines the
iPhone/iPad family, falling back to the device idiom when unavailable; this also
supports iPhone-only apps running on iPad simulators. Without a scene, or when the
dimensions are not recognized, the version remains `.simulator`. The type
remains `.simulator` and `isSimulator` remains `true`.
Real-device and macOS identification are unchanged, and the legacy
`Device.version()` continues to return `.simulator` on simulators.

#### iPhone

| Portrait width x height (pt) | Version |
| --- | --- |
| 320 x 568 | `.simulatorIphone4_0Inch` |
| 375 x 667 | `.simulatorIphone4_7Inch` |
| 414 x 736 | `.simulatorIphone5_5Inch` |
| 375 x 812 | `.simulatorIphone5_8Inch` |
| 390 x 844 / 393 x 852 / 414 x 896 | `.simulatorIphone6_1Inch` |
| 402 x 874 | `.simulatorIphone6_3Inch` |
| 420 x 912 | `.simulatorIphone6_5Inch` |
| 428 x 926 / 430 x 932 | `.simulatorIphone6_7Inch` |
| 440 x 956 | `.simulatorIphone6_9Inch` |

The table uses representative sizes, not exact model identification: 375 x 812
uses 5.8 inches for both 5.4- and 5.8-inch models, and 414 x 896 uses 6.1 inches
for both 6.1- and 6.5-inch models.

#### iPad

| Portrait width x height (pt) | Version |
| --- | --- |
| 768 x 1024 | `.simulatorIpad9_7Inch` (7.9-inch mini: `.simulatorIpad7_9Inch`) |
| 744 x 1133 | `.simulatorIpad8_3Inch` |
| 810 x 1080 | `.simulatorIpad10_2Inch` |
| 834 x 1112 | `.simulatorIpad10_5Inch` |
| 820 x 1180 | `.simulatorIpad10_9Inch` (11-inch Air: `.simulatorIpad11Inch`) |
| 834 x 1194 / 834 x 1210 | `.simulatorIpad11Inch` |
| 1024 x 1366 | `.simulatorIpad12_9Inch` (13-inch Air: `.simulatorIpad13Inch`) |
| 1032 x 1376 | `.simulatorIpad13Inch` |

For shared iPad dimensions, `SIMULATOR_MODEL_IDENTIFIER` distinguishes known
mini and Air models. Missing or unrecognized identifiers use the representative
size listed first. Classification is internal to
[SimulatorDeviceVersion.swift](MMTToolForDevice/Classes/SimulatorDeviceVersion.swift)
and does not use `UIScreen.main` or window dimensions.

### macOS device information

When building the Swift sources for macOS, call
`MMTToolForDevice.configDevice(screen: screen)` on the main actor. Pass the
`NSScreen` you want to measure, or omit it to look up the Mac model without a
display. The returned model contains full-display dimensions in points when a
screen is supplied, plus the Mac family (`type`) and model (`version`) based on
`hw.model`. The internal lookup lives in
[MacDeviceIdentity.swift](MMTToolForDevice/Classes/MacDeviceIdentity.swift).
Unmapped models return `.unknown` for `version`; some older
identifiers still provide a known family. See
[Apple's model identifier reference](https://support.apple.com/en-us/102767).
The CocoaPods spec still declares iOS only.

### Convenience helpers

```swift
Device.isPhone()          // true on iPhone
Device.isPad()            // true on iPad
Device.isPod()            // true on iPod touch
Device.isSimulator()      // true on the Simulator
Device.isRetina()         // true on Retina displays
Device.hasDynamicIsland   // true on models with a Dynamic Island
```

### Comparing screen sizes

`Size` conforms to `Comparable`, so you can compare sizes with the standard
operators:

```swift
if Device.size() > .screen4_7Inch {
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
`configDevice(windowScene:)` and displays the returned device information.

## Author

NealWills, nealwills93@gmail.com

## License

MMTToolForDevice is available under the MIT license. See the [LICENSE](LICENSE) file for more info.
