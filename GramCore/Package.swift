// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GramCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "GramCore",
            targets: ["GramCore"]
        )
    ],
    targets: [
        .target(
            name: "GramCore"
        ),
        .testTarget(
            name: "GramCoreTests",
            dependencies: ["GramCore"]
        )
    ]
)
