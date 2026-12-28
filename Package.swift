// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "Chrono",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "ChronoCore",
            targets: ["ChronoCore"]
        ),
        .executable(
            name: "Chrono",
            targets: ["Chrono"]
        )
    ],
    targets: [
        .target(
            name: "ChronoCore"
        ),
        .executableTarget(
            name: "Chrono",
            dependencies: ["ChronoCore"]
        ),
        .testTarget(
            name: "ChronoCoreTests",
            dependencies: ["ChronoCore"]
        )
    ]
)
