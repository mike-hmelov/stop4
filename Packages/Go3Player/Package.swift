// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Go3Player",
    platforms: [
        .tvOS(.v18)
    ],
    products: [
        .library(
            name: "Go3Player",
            targets: ["Go3Player"]
        )
    ],
    dependencies: [
        .package(path: "../Go3Core"),
        .package(path: "../Go3Models"),
        .package(path: "../Go3Networking"),
        .package(path: "../Go3Telemetry")
    ],
    targets: [
        .target(
            name: "Go3Player",
            dependencies: [
                .product(name: "Go3Core", package: "Go3Core"),
                .product(name: "Go3Models", package: "Go3Models"),
                .product(name: "Go3Networking", package: "Go3Networking"),
                .product(name: "Go3Telemetry", package: "Go3Telemetry")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "Go3PlayerTests",
            dependencies: [
                "Go3Player",
                .product(name: "Go3Core", package: "Go3Core"),
                .product(name: "Go3Models", package: "Go3Models"),
                .product(name: "Go3Networking", package: "Go3Networking"),
                .product(name: "Go3Telemetry", package: "Go3Telemetry")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
