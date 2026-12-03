// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

// Swift Package Manager support for the rooted_detector Flutter plugin.
// CocoaPods support is kept in ../rooted_detector.podspec; both use the same
// sources (Sources/rooted_detector) and the same prebuilt binary
// (Frameworks/RootedDetector.xcframework).
let package = Package(
    name: "rooted_detector",
    platforms: [
        .iOS("12.0")
    ],
    products: [
        .library(name: "rooted-detector", targets: ["rooted_detector"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        // Prebuilt jailbreak-detection SDK (built by rooted_detector_ios CI).
        // It ships its own privacy manifest inside the framework.
        .binaryTarget(
            name: "RootedDetector",
            path: "Frameworks/RootedDetector.xcframework"
        ),
        // The Flutter method-channel bridge.
        .target(
            name: "rooted_detector",
            dependencies: [
                "RootedDetector",
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ]
        )
    ]
)
