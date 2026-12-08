# Changelog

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
