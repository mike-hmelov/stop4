// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Go3Networking",
    platforms: [
        .tvOS(.v18)
    ],
    products: [
        .library(
            name: "Go3Networking",
            targets: ["Go3Networking"]
        )
    ],
    dependencies: [
        .package(path: "../Go3Core"),
        .package(path: "../Go3Models")
    ],
    targets: [
        .target(
            name: "Go3Networking",
            dependencies: [
                .product(name: "Go3Core", package: "Go3Core"),
                .product(name: "Go3Models", package: "Go3Models")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "Go3NetworkingTests",
            dependencies: [
                "Go3Networking",
                .product(name: "Go3Core", package: "Go3Core"),
                .product(name: "Go3Models", package: "Go3Models")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
