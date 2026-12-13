// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Go3Telemetry",
    platforms: [
        .tvOS(.v18)
    ],
    products: [
        .library(
            name: "Go3Telemetry",
            targets: ["Go3Telemetry"]
        )
    ],
    dependencies: [
        .package(path: "../Go3Core"),
        .package(path: "../Go3Models"),
        .package(path: "../Go3Networking")
    ],
    targets: [
        .target(
            name: "Go3Telemetry",
            dependencies: [
                .product(name: "Go3Core", package: "Go3Core"),
                .product(name: "Go3Models", package: "Go3Models"),
                .product(name: "Go3Networking", package: "Go3Networking")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
