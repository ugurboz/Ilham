// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ContentKit",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "ContentKit", targets: ["ContentKit"])
    ],
    dependencies: [
        .package(path: "../CoreKit")
    ],
    targets: [
        .target(
            name: "ContentKit",
            dependencies: [.product(name: "CoreKit", package: "CoreKit")],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ContentKitTests",
            dependencies: ["ContentKit", .product(name: "CoreKit", package: "CoreKit")]
        )
    ]
)
