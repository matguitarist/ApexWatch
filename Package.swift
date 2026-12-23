// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ApexWatch",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "ApexWatchKit", targets: ["ApexWatchKit"]),
        .executable(name: "ApexWatch", targets: ["ApexWatch"]),
        .executable(name: "apexwatch-cli", targets: ["ApexWatchCLI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/matguitarist/AppShellKit", from: "0.5.0"),
        .package(url: "https://github.com/matguitarist/LogKit", from: "0.8.0"),
        .package(url: "https://github.com/matguitarist/AppTestKit", from: "0.4.0"),
    ],
    targets: [
        .target(
            name: "ApexWatchKit",
            dependencies: [.product(name: "LogKit", package: "LogKit")]
        ),
        .executableTarget(
            name: "ApexWatch",
            dependencies: [
                "ApexWatchKit",
                .product(name: "AppShellDesign", package: "AppShellKit"),
                .product(name: "AppShellUpdates", package: "AppShellKit"),
                .product(name: "LogKitUI", package: "LogKit"),
                .product(name: "AppTestKit", package: "AppTestKit"),
            ],
            swiftSettings: [.defaultIsolation(MainActor.self)],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        .executableTarget(
            name: "ApexWatchCLI",
            dependencies: ["ApexWatchKit"]
        ),
        .testTarget(
            name: "ApexWatchKitTests",
            dependencies: ["ApexWatchKit", .product(name: "LogKit", package: "LogKit")]
        ),
    ]
)
