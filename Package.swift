// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TripleAMiniaturenLauncher",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "TripleAMiniaturenLauncher", targets: ["TripleAMiniaturenLauncher"]),
        .executable(name: "MiniaturenCoreTests", targets: ["MiniaturenCoreTests"])
    ],
    targets: [
        .target(name: "MiniaturenCore", path: "macos/Sources/MiniaturenCore"),
        .executableTarget(
            name: "TripleAMiniaturenLauncher",
            dependencies: ["MiniaturenCore"],
            path: "macos/Sources/TripleAMiniaturenLauncher"
        ),
        .executableTarget(
            name: "MiniaturenCoreTests",
            dependencies: ["MiniaturenCore"],
            path: "macos/Tests/MiniaturenCoreTests"
        )
    ]
)
