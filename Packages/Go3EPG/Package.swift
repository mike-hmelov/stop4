// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Go3EPG",
    platforms: [
        .tvOS(.v18)
    ],
    products: [
        .library(
            name: "Go3EPG",
            targets: ["Go3EPG"]
        )
    ],
    dependencies: [
        .package(path: "../Go3Core"),
        .package(path: "../Go3Models"),
        .package(path: "../Go3Networking")
    ],
    targets: [
        .target(
            name: "Go3EPG",
            dependencies: [
                .product(name: "Go3Core", package: "Go3Core"),
                .product(name: "Go3Models", package: "Go3Models"),
                .product(name: "Go3Networking", package: "Go3Networking")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "Go3EPGTests",
            dependencies: [
                "Go3EPG",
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
