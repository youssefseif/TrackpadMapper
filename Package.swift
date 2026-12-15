// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TrackpadMapper",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "TrackpadMapper", targets: ["TrackpadMapper"])
    ],
    targets: [
        .target(
            name: "CMultitouch",
            path: "Sources/CMultitouch",
            publicHeadersPath: "include"
        ),
        .executableTarget(
            name: "TrackpadMapper",
            dependencies: ["CMultitouch"],
            path: "Sources/TrackpadMapper"
        )
    ]
)
