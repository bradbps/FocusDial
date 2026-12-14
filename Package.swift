// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FocusDial",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "FocusDial",
            targets: ["FocusDial"]
        )
    ],
    targets: [
        .executableTarget(
            name: "FocusDial",
            path: "Sources/FocusDial"
        ),
        .testTarget(
            name: "FocusDialTests",
            dependencies: ["FocusDial"],
            path: "Tests/FocusDialTests"
        )
    ]
)
