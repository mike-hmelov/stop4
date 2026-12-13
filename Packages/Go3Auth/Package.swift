// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Go3Auth",
    platforms: [
        .tvOS(.v18)
    ],
    products: [
        .library(
            name: "Go3Auth",
            targets: ["Go3Auth"]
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
            name: "Go3Auth",
            dependencies: [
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
