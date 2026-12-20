// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CarCastTVBoxEngine",
    platforms: [.iOS(.v18), .macOS(.v10_15)],
    products: [
        .library(name: "CarCastTVBoxEngine", targets: ["CarCastTVBoxEngine"]),
        .library(name: "CarCastTVBoxJavaScript", targets: ["CarCastTVBoxJavaScript"]),
        .library(name: "CarCastTVBoxPython", targets: ["CarCastTVBoxPython"]),
        .library(name: "CarCastTVBoxJar", targets: ["CarCastTVBoxJar"])
    ],
    targets: [
        .target(name: "CarCastTVBoxEngine"),
        .target(
            name: "YingxiaQuickJS",
            path: "Vendor/QuickJS",
            exclude: ["LICENSE", "UPSTREAM.md"],
            sources: ["quickjs.c", "libregexp.c", "libunicode.c", "dtoa.c", "TVScript.c"],
            publicHeadersPath: "include",
            cSettings: [.define("_GNU_SOURCE"), .define("QUICKJS_NG_BUILD"), .define("NDEBUG")]
        ),
        .target(name: "CarCastTVBoxJavaScript", dependencies: ["CarCastTVBoxEngine", "YingxiaQuickJS"]),
        .target(name: "CarCastTVBoxPythonBridge"),
        .target(name: "CarCastTVBoxPython", dependencies: ["CarCastTVBoxEngine", "CarCastTVBoxPythonBridge"],
                resources: [.copy("Runtime")]),
        .target(name: "CarCastTVBoxJar", dependencies: ["CarCastTVBoxEngine"]),
        .testTarget(name: "CarCastTVBoxEngineTests", dependencies: ["CarCastTVBoxEngine"]),
        .testTarget(name: "CarCastTVBoxJavaScriptTests", dependencies: ["CarCastTVBoxJavaScript"])
    ]
)
