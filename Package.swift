// swift-tools-version: 6.0
// Package.swift is the SDK's build file: the iOS version of paymentsdk/build.gradle.kts.

import PackageDescription

let package = Package(
    name: "PaymentSDK",
    // The language of the strings in Resources/Localizable.xcstrings (≈ the default `values/strings.xml`).
    defaultLocalization: "en",
    // iOS 17 is the minimum (like minSdk). macOS 14 is only there so `swift test` can run on a Mac.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        // What other apps can depend on (like the AAR / Maven artifact Android publishes).
        .library(name: "PaymentSDK", targets: ["PaymentSDK"]),
    ],
    targets: [
        // `resources: [.process(...)]` bundles the string catalog into the SDK, readable through `Bundle.module`
        // (≈ a library's `res/` folder).
        .target(name: "PaymentSDK", resources: [.process("Resources")]),
        .testTarget(name: "PaymentSDKTests", dependencies: ["PaymentSDK"]),
    ],
    swiftLanguageModes: [.v6]
)
