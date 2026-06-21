// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ClashSpeedbar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "ClashSpeedbar", targets: ["ClashSpeedbar"])
    ],
    targets: [
        .target(name: "ClashSpeedbarCore"),
        .executableTarget(
            name: "ClashSpeedbar",
            dependencies: ["ClashSpeedbarCore"]
        ),
        .testTarget(
            name: "ClashSpeedbarCoreTests",
            dependencies: ["ClashSpeedbarCore"]
        )
    ]
)
