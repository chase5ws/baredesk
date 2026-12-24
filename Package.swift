// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "BareDesk",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "BareDeskCore", targets: ["BareDeskCore"]),
        .executable(name: "baredesk", targets: ["baredesk"]),
        .executable(name: "baredesk-dock", targets: ["baredesk-dock"]),
    ],
    targets: [
        .target(name: "BareDeskCore"),
        .executableTarget(name: "baredesk", dependencies: ["BareDeskCore"]),
        // The Dock, based on ProperBar (MIT, see LICENSES/ProperBar.txt).
        .target(name: "ProperBarCore"),
        .executableTarget(
            name: "baredesk-dock",
            dependencies: ["ProperBarCore"],
            path: "Sources/ProperBar",
            linkerSettings: [.linkedFramework("CoreWLAN"), .linkedFramework("ScreenCaptureKit")]
        ),
        .testTarget(name: "BareDeskCoreTests", dependencies: ["BareDeskCore"]),
        .testTarget(name: "ProperBarCoreTests", dependencies: ["ProperBarCore"]),
        .testTarget(name: "ProperBarFunctionalTests"),
    ],
    swiftLanguageModes: [.v5]
)
