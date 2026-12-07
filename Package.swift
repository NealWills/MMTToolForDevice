// swift-tools-version:5.5
import PackageDescription

let package = Package(
    name: "MMTToolForDevice",
    platforms: [
        .iOS(.v13),
        .macOS("13.1")
    ],
    products: [
        .library(
            name: "MMTToolForDevice",
            targets: ["MMTToolForDevice"]
        )
    ],
    targets: [
        .target(
            name: "MMTToolForDevice",
            path: "MMTToolForDevice/Classes"
        )
    ]
)
