// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "nestwift",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(name: "Nestwift", targets: ["Nestwift"]),
        .executable(name: "SpikeHello", targets: ["SpikeHello"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-nio.git", from: "2.86.0"),
        .package(url: "https://github.com/apple/swift-http-types.git", from: "1.4.0"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.6.0"),
    ],
    targets: [
        .target(
            name: "NestwiftCore",
            dependencies: []
        ),
        .target(
            name: "NestwiftHTTP",
            dependencies: [
                "NestwiftCore",
                .product(name: "HTTPTypes", package: "swift-http-types"),
                .product(name: "NIOCore", package: "swift-nio"),
            ]
        ),
        .target(
            name: "NestwiftRouter",
            dependencies: [
                "NestwiftCore",
                "NestwiftHTTP",
                .product(name: "HTTPTypes", package: "swift-http-types"),
            ]
        ),
        .target(
            name: "NestwiftTransport",
            dependencies: [
                "NestwiftCore",
                "NestwiftHTTP",
                "NestwiftRouter",
                .product(name: "HTTPTypes", package: "swift-http-types"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
                .product(name: "Logging", package: "swift-log"),
            ]
        ),
        .target(
            name: "Nestwift",
            dependencies: [
                "NestwiftCore",
                "NestwiftHTTP",
                "NestwiftRouter",
                "NestwiftTransport",
            ]
        ),
        .executableTarget(
            name: "SpikeHello",
            dependencies: [
                "Nestwift",
                .product(name: "HTTPTypes", package: "swift-http-types"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "Logging", package: "swift-log"),
            ]
        ),
        .testTarget(
            name: "NestwiftRouterTests",
            dependencies: [
                "NestwiftRouter",
                "NestwiftHTTP",
                "NestwiftCore",
                .product(name: "HTTPTypes", package: "swift-http-types"),
                .product(name: "NIOCore", package: "swift-nio"),
            ]
        ),
    ]
)
