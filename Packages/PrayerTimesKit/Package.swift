// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PrayerTimesKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PrayerTimesKit", targets: ["PrayerTimesKit"])
    ],
    dependencies: [
        .package(path: "../CoreKit")
    ],
    targets: [
        .target(name: "PrayerTimesKit", dependencies: ["CoreKit"]),
        .testTarget(name: "PrayerTimesKitTests", dependencies: ["PrayerTimesKit"])
    ]
)
