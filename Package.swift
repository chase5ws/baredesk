// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "BareDesk",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "BareDeskCore", targets: ["BareDeskCore"]),
        .executable(name: "baredesk", targets: ["baredesk"])
    ],
    targets: [
        .target(
            name: "BareDeskCore",
            path: "Sources/BareDeskCore"
        ),
        .executableTarget(
            name: "baredesk",
            dependencies: ["BareDeskCore"],
            path: "Sources/baredesk"
        ),
        .testTarget(
            name: "BareDeskCoreTests",
            dependencies: ["BareDeskCore"],
            path: "Tests/BareDeskCoreTests"
        )
    ]
)
