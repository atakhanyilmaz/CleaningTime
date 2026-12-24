// swift-tools-version: 6.0

import Foundation
import PackageDescription

let cltTestingMacrosPlugin =
    "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"

var testSwiftSettings: [SwiftSetting] = []
if FileManager.default.fileExists(atPath: cltTestingMacrosPlugin) {
    testSwiftSettings.append(
        .unsafeFlags(["-load-plugin-library", cltTestingMacrosPlugin])
    )
}

let package = Package(
    name: "CleaningTime",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "CleaningTimeCore",
            targets: ["CleaningTimeCore"]
        ),
        .executable(
            name: "CleaningTime",
            targets: ["CleaningTime"]
        )
    ],
    targets: [
        .target(
            name: "CleaningTimeCore",
            path: "Sources/CleaningTimeCore",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon")
            ]
        ),
        .executableTarget(
            name: "CleaningTime",
            dependencies: ["CleaningTimeCore"],
            path: "Sources/CleaningTimeApp",
            resources: [
                .copy("Resources")
            ]
        ),
        .testTarget(
            name: "CleaningTimeCoreTests",
            dependencies: ["CleaningTimeCore"],
            path: "Tests/CleaningTimeCoreTests",
            swiftSettings: testSwiftSettings
        )
    ]
)
