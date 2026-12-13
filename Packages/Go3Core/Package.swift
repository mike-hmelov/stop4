// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Go3Core",
    platforms: [
        .tvOS(.v18)
    ],
    products: [
        .library(
            name: "Go3Core",
            targets: ["Go3Core"]
        )
    ],
    targets: [
        .target(
            name: "Go3Core",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "Go3CoreTests",
            dependencies: ["Go3Core"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
