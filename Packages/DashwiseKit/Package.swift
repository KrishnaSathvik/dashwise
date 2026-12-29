// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DashwiseKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "DashwiseKit", targets: ["DashwiseKit"])],
    targets: [
        .target(name: "DashwiseKit"),
        .testTarget(name: "DashwiseKitTests", dependencies: ["DashwiseKit"], resources: [.copy("Fixtures")]),
    ]
)
