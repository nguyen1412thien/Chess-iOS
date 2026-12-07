// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ChessKit",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "ChessCore", targets: ["ChessCore"]),
        .library(name: "ChessEngine", targets: ["ChessEngine"]),
        .library(name: "ChessLevels", targets: ["ChessLevels"]),
        .library(name: "ChessCoachKit", targets: ["ChessCoachKit"]),
        .executable(name: "chesstool", targets: ["chesstool"])
    ],
    targets: [
        .target(
            name: "ChessCore"
        ),
        .target(
            name: "ChessEngine",
            dependencies: ["ChessCore"],
            resources: [
                .process("Resources")
            ],
            swiftSettings: [
                .unsafeFlags(["-Ounchecked", "-cross-module-optimization"], .when(configuration: .release))
            ]
        ),
        .target(
            name: "ChessLevels",
            dependencies: ["ChessCore", "ChessEngine"]
        ),
        .target(
            name: "ChessCoachKit",
            dependencies: ["ChessCore", "ChessEngine"]
        ),
        .executableTarget(
            name: "chesstool",
            dependencies: ["ChessCore", "ChessEngine", "ChessLevels", "ChessCoachKit"]
        ),
        .testTarget(
            name: "ChessKitTests",
            dependencies: ["ChessCore", "ChessEngine", "ChessLevels", "ChessCoachKit"]
        )
    ]
)
