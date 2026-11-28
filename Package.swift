// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "StowRow",
    platforms: [.macOS("27.0")],
    products: [.executable(name: "StowRow", targets: ["StowRow"])],
    targets: [
        .target(name: "StowRowCore"),
        .executableTarget(name: "StowRow", dependencies: ["StowRowCore"]),
        .testTarget(name: "StowRowCoreTests", dependencies: ["StowRowCore"])
    ]
)
