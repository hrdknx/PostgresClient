// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PostgresClient",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "PostgresClient", targets: ["PostgresClient"])
    ],
    dependencies: [
        .package(url: "https://github.com/vapor/postgres-nio.git", from: "1.14.0"),
    ],
    targets: [
        .executableTarget(
            name: "PostgresClient",
            dependencies: [
                .product(name: "PostgresNIO", package: "postgres-nio"),
            ],
            path: "PostgresClient"
        ),
    ]
)
