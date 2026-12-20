// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CarCastTVBoxEngine",
    platforms: [.iOS(.v18), .macOS(.v10_15)],
    products: [
        .library(name: "CarCastTVBoxEngine", targets: ["CarCastTVBoxEngine"])
    ],
    targets: [
        .target(name: "CarCastTVBoxEngine"),
        .testTarget(name: "CarCastTVBoxEngineTests", dependencies: ["CarCastTVBoxEngine"])
    ]
)
