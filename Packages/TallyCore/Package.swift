// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "TallyCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "TallyKit", targets: ["TallyKit"]),
        .library(name: "TallyStore", targets: ["TallyStore"]),
        .library(name: "ContextObservers", targets: ["ContextObservers"]),
        .library(name: "SuggestionEngine", targets: ["SuggestionEngine"]),
        .library(name: "Scheduler", targets: ["Scheduler"]),
        .library(name: "ExportSinks", targets: ["ExportSinks"]),
        .library(name: "TallyTesting", targets: ["TallyTesting"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "6.29.0"),
    ],
    targets: [
        .target(name: "TallyKit"),
        .target(
            name: "TallyStore",
            dependencies: [
                "TallyKit",
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),
        .target(
            name: "ContextObservers",
            dependencies: ["TallyKit"]
        ),
        .target(
            name: "SuggestionEngine",
            dependencies: ["TallyKit"]
        ),
        .target(
            name: "Scheduler",
            dependencies: ["TallyKit"]
        ),
        .target(
            name: "ExportSinks",
            dependencies: ["TallyKit"]
        ),
        .target(
            name: "TallyTesting",
            dependencies: ["TallyKit", "SuggestionEngine"]
        ),
        .testTarget(
            name: "TallyKitTests",
            dependencies: ["TallyKit", "TallyTesting"]
        ),
        .testTarget(
            name: "TallyStoreTests",
            dependencies: ["TallyStore", "TallyTesting"]
        ),
        .testTarget(
            name: "ContextObserversTests",
            dependencies: ["ContextObservers", "TallyTesting"]
        ),
        .testTarget(
            name: "SuggestionEngineTests",
            dependencies: ["SuggestionEngine", "TallyTesting"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "SchedulerTests",
            dependencies: ["Scheduler", "TallyTesting"]
        ),
        .testTarget(
            name: "ExportSinksTests",
            dependencies: ["ExportSinks", "TallyTesting"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
