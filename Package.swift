// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FreeMic",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "FreeMic",
            dependencies: ["FreeBudsKit", "FreeMicCore"],
            path: "Sources/FreeMic"
        ),
        // Huawei headset protocol. No Apple frameworks, so it's testable without a headset.
        .target(
            name: "FreeBudsKit",
            path: "Sources/FreeBudsKit"
        ),
        // Rules that need no Apple frameworks: which mic to use, version numbers.
        .target(
            name: "FreeMicCore",
            path: "Sources/FreeMicCore"
        ),
        .testTarget(
            name: "FreeMicCoreTests",
            dependencies: ["FreeMicCore"],
            path: "Tests/FreeMicCoreTests"
        ),
        .testTarget(
            name: "FreeBudsKitTests",
            dependencies: ["FreeBudsKit"],
            path: "Tests/FreeBudsKitTests"
        )
    ]
)
