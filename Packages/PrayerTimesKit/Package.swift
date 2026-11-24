// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PrayerTimesKit",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "PrayerTimesKit", targets: ["PrayerTimesKit"])
    ],
    dependencies: [
        .package(path: "../CoreKit")
    ],
    targets: [
        .target(
            name: "PrayerTimesKit",
            dependencies: ["CoreKit"],
            resources: [.copy("Resources/seed-9541.json"), .copy("Resources/catalog-seed.json")]
        ),
        .testTarget(name: "PrayerTimesKitTests", dependencies: ["PrayerTimesKit", .product(name: "CoreKit", package: "CoreKit")])
    ]
)
