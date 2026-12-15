// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LaunchpadClassic",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "LaunchpadClassic", targets: ["LaunchpadClassic"])
    ],
    targets: [
        .executableTarget(
            name: "LaunchpadClassic",
            path: "Sources/LaunchpadClassic"
        )
    ]
)
