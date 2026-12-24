// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FreeMic",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "FreeMic",
            dependencies: ["FreeBudsKit"],
            path: "Sources/FreeMic"
        ),
        // Huawei headset protocol. No Apple frameworks, so it's testable without a headset.
        .target(
            name: "FreeBudsKit",
            path: "Sources/FreeBudsKit"
        ),
        .testTarget(
            name: "FreeBudsKitTests",
            dependencies: ["FreeBudsKit"],
            path: "Tests/FreeBudsKitTests"
        )
    ]
)
