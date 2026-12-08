// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SnapTab",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "SnapTabCore", targets: ["SnapTabCore"]),
        .executable(name: "SnapTab", targets: ["SnapTabApp"]),
    ],
    targets: [
        .target(name: "SnapTabCore"),
        .executableTarget(name: "SnapTabApp", dependencies: ["SnapTabCore"]),
        .executableTarget(name: "SnapTabTests", dependencies: ["SnapTabCore"], path: "Tests/SnapTabTests"),
    ]
)
