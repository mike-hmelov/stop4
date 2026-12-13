// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Go3Models",
    platforms: [
        .tvOS(.v18)
    ],
    products: [
        .library(
            name: "Go3Models",
            targets: ["Go3Models"]
        )
    ],
    targets: [
        .target(
            name: "Go3Models",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "Go3ModelsTests",
            dependencies: ["Go3Models"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
