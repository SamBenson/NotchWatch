// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NotchWatch",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "NotchWatch",
            path: "Sources/NotchWatch",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
