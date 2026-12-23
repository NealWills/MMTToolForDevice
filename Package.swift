// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "MMTToolForDevice",
    platforms: [
        .iOS(.v13),
        .macOS("13.1"),
    ],
    products: [
        .library(
            name: "MMTToolForDevice",
            targets: ["MMTToolForDevice"]
        ),
    ],
    targets: [
        .target(
            name: "MMTToolForDevice",
            path: "MMTToolForDevice/Classes",
            exclude: ["MMTToolForDeviceList.md"]
        ),
        .testTarget(
            name: "MMTToolForDeviceTests",
            dependencies: ["MMTToolForDevice"],
            path: "Example/Tests",
            exclude: ["MMTToolForDeviceWindowMonitorAppium.mjs", "Info.plist"]
        ),
    ]
)
