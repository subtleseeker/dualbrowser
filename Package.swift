// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DualBrowser",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "DualBrowser",
            targets: ["DualBrowser"]
        ),
    ],
    targets: [
        .executableTarget(
            name: "DualBrowser",
            dependencies: [],
            path: "Sources/DualBrowser"
        ),
    ]
)
