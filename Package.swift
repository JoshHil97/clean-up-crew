// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "StorageCleaner",
    platforms: [
        // macOS 14 (Sonoma): required by Swift Charts' `SectorMark` (pie) and
        // the native `ContentUnavailableView`. The engine target itself is
        // compatible further back, but the app UI targets 14+.
        .macOS(.v14)
    ],
    products: [
        // The reusable engine: models, scanners, categorisation, duplicate
        // detection, safety rules and the cleaning engine. UI-agnostic and
        // unit-testable.
        .library(name: "StorageCleanerCore", targets: ["StorageCleanerCore"]),
        // The SwiftUI application. Depends on the Core engine.
        .executable(name: "StorageCleaner", targets: ["StorageCleanerApp"])
    ],
    targets: [
        .target(
            name: "StorageCleanerCore",
            path: "Sources/StorageCleanerCore"
        ),
        .executableTarget(
            name: "StorageCleanerApp",
            dependencies: ["StorageCleanerCore"],
            path: "Sources/StorageCleanerApp"
        ),
        .testTarget(
            name: "StorageCleanerCoreTests",
            dependencies: ["StorageCleanerCore"],
            path: "Tests/StorageCleanerCoreTests"
        )
    ]
)
