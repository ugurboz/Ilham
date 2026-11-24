// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IlhamUI",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "IlhamUI", targets: ["IlhamUI"])
    ],
    dependencies: [
        .package(path: "../CoreKit"),
        .package(path: "../PrayerTimesKit"),
        .package(path: "../ContentKit")
    ],
    targets: [
        .target(
            name: "IlhamUI",
            dependencies: [
                .product(name: "CoreKit", package: "CoreKit"),
                .product(name: "PrayerTimesKit", package: "PrayerTimesKit"),
                .product(name: "ContentKit", package: "ContentKit")
            ],
            resources: [.copy("Resources/Fonts"), .copy("Resources/Sounds"), .process("Resources/Media.xcassets")]
        ),
        .testTarget(
            name: "IlhamUITests",
            dependencies: [
                "IlhamUI",
                .product(name: "CoreKit", package: "CoreKit"),
                .product(name: "PrayerTimesKit", package: "PrayerTimesKit"),
                .product(name: "ContentKit", package: "ContentKit")
            ]
        )
    ]
)
