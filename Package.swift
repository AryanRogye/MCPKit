// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "MCPKit",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "MCPKit",
            targets: ["MCPKit"]
        ),
    ],
    dependencies: [
        .package(
            url: "https://github.com/modelcontextprotocol/swift-sdk.git",
            from: "0.12.1"
        ),
        .package(
            url: "https://github.com/sindresorhus/Defaults.git",
            from: "9.0.9"
        ),
        .package(
            url: "https://github.com/hummingbird-project/hummingbird.git",
            from: "2.0.0"
        ),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
            name: "MCPKit",
            dependencies: [
                .product(name: "MCP", package: "swift-sdk"),
                .product(name: "Defaults", package: "Defaults"),
                .product(name: "Hummingbird", package: "hummingbird"),
            ],
        ),

    ]
)
