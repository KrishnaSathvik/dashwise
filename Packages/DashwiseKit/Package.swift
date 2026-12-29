// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DashwiseKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "DashwiseKit", targets: ["DashwiseKit"])],
    targets: [
        // Reading a photo is heavy arithmetic. Without this it takes half a minute in a debug build.
        .target(name: "DashwiseKit", swiftSettings: [.unsafeFlags(["-O"], .when(configuration: .debug))]),
        .testTarget(name: "DashwiseKitTests", dependencies: ["DashwiseKit"], resources: [.copy("Fixtures")]),
    ]
)
