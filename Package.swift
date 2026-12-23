// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "SwiftCommons",
    platforms: [.macOS(.v15), .iOS(.v18), .macCatalyst(.v18)],
    products: [
        .library(
            name: "SwiftCommons",
            targets: ["SwiftCommons"]),
        .library(
            name: "SwiftCommonsTestSupport",
            targets: ["SwiftCommonsTestSupport"]),
        .library(
            name: "SwiftCommonsSpeech",
            targets: ["SwiftCommonsSpeech"]),
        .library(
            name: "SwiftCommonsTracking",
            targets: ["SwiftCommonsTracking"]),
        .library(
            name: "SwiftCommonsTrackingUI",
            targets: ["SwiftCommonsTrackingUI"]),
    ],
    traits: [
        .trait(
            name: "SwiftData",
            description:
                "Enables the SwiftData-backed APIs: ModelContainer helpers and the SwiftData sync stores"),
        .trait(
            name: "CSV", description: "Enables lightweight CSV parsing and serialization helpers"),
        .default(enabledTraits: ["SwiftData"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-docc-plugin", from: "1.5.0"),
        .package(url: "https://github.com/maniramezan/SwiftTestCommons.git", from: "0.5.0"),
    ],
    targets: [
        .target(
            name: "SwiftCommons"),
        .target(
            name: "SwiftCommonsTestSupport",
            dependencies: [
                "SwiftCommons",
                "SwiftCommonsTracking",
                .product(name: "TestCommons", package: "SwiftTestCommons"),
            ]),
        .target(
            name: "SwiftCommonsSpeech",
            dependencies: ["SwiftCommons"]),
        .target(
            name: "SwiftCommonsTracking",
            dependencies: ["SwiftCommons"]),
        .target(
            name: "SwiftCommonsTrackingUI",
            dependencies: ["SwiftCommonsTracking"]),
        .testTarget(
            name: "SwiftCommonsTests",
            dependencies: [
                "SwiftCommons", "SwiftCommonsTestSupport", "SwiftCommonsSpeech",
                "SwiftCommonsTracking", "SwiftCommonsTrackingUI",
                .product(name: "TestCommons", package: "SwiftTestCommons"),
                .product(name: "TestCommonsUI", package: "SwiftTestCommons"),
            ],
            plugins: [
                .plugin(name: "SwiftFormatLintPlugin")
            ]),
        .plugin(
            name: "SwiftFormatLintPlugin",
            capability: .buildTool()),
    ],
    swiftLanguageModes: [.v6]
)
