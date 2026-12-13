// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Go3Features",
    platforms: [
        .tvOS(.v18)
    ],
    products: [
        .library(
            name: "Go3Features",
            targets: ["Go3Features"]
        )
    ],
    dependencies: [
        .package(path: "../Go3Core"),
        .package(path: "../Go3Models"),
        .package(path: "../Go3Networking"),
        .package(path: "../Go3EPG"),
        .package(path: "../Go3Player"),
        .package(path: "../Go3Auth"),
        .package(path: "../Go3Telemetry")
    ],
    targets: [
        .target(
            name: "Go3Features",
            dependencies: [
                .product(name: "Go3Core", package: "Go3Core"),
                .product(name: "Go3Models", package: "Go3Models"),
                .product(name: "Go3Networking", package: "Go3Networking"),
                .product(name: "Go3EPG", package: "Go3EPG"),
                .product(name: "Go3Player", package: "Go3Player"),
                .product(name: "Go3Auth", package: "Go3Auth"),
                .product(name: "Go3Telemetry", package: "Go3Telemetry")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "Go3FeaturesTests",
            dependencies: [
                "Go3Features",
                .product(name: "Go3Models", package: "Go3Models")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
