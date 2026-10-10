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

- iOS 12.0+
- Swift 5.0+
- Xcode 12 or later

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
`Example` directory first.

## Author

NealWills, nealwills93@gmail.com

## License

MMTToolForDevice is available under the MIT license. See the [LICENSE](LICENSE) file for more info.
