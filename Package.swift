// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Stilldesk",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "StilldeskCore", targets: ["StilldeskCore"]),
        .executable(name: "stilldesk", targets: ["stilldesk"]),
        .executable(name: "stilldesk-dock", targets: ["stilldesk-dock"]),
    ],
    targets: [
        .target(name: "StilldeskCore"),
        .executableTarget(name: "stilldesk", dependencies: ["StilldeskCore"]),
        // The Dock, based on ProperBar (MIT, see LICENSES/ProperBar.txt).
        .target(name: "ProperBarCore"),
        .executableTarget(
            name: "stilldesk-dock",
            dependencies: ["ProperBarCore"],
            path: "Sources/ProperBar",
            linkerSettings: [.linkedFramework("CoreWLAN"), .linkedFramework("ScreenCaptureKit")]
        ),
        .testTarget(name: "StilldeskCoreTests", dependencies: ["StilldeskCore"]),
        .testTarget(name: "ProperBarCoreTests", dependencies: ["ProperBarCore"]),
        .testTarget(name: "ProperBarFunctionalTests"),
    ],
    swiftLanguageModes: [.v5]
)
