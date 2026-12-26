// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WardrobeKit",
    platforms: [.iOS("26.0"), .macOS("15.0")],
    products: [.library(name: "WardrobeKit", targets: ["WardrobeKit"])],
    targets: [
        .target(name: "WardrobeKit"),
        .testTarget(name: "WardrobeKitTests", dependencies: ["WardrobeKit"]),
    ]
)
