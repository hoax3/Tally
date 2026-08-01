// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Tally",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(path: "../../Packages/TallyCore"),
    ],
    targets: [
        .executableTarget(
            name: "Tally",
            dependencies: [
                .product(name: "TallyKit", package: "TallyCore"),
                .product(name: "TallyStore", package: "TallyCore"),
                .product(name: "ContextObservers", package: "TallyCore"),
                .product(name: "SuggestionEngine", package: "TallyCore"),
                .product(name: "Scheduler", package: "TallyCore"),
                .product(name: "ExportSinks", package: "TallyCore"),
            ],
            exclude: [
                "Resources/Info.plist",
                "Resources/Tally.entitlements",
                "Resources/AppIcon.icns",
                "Resources/MenuBarIcon.png",
                "Resources/MenuBarIcon@2x.png",
                "Update/README.md",
            ]
        ),
        .testTarget(
            name: "TallyAppTests",
            dependencies: [
                "Tally",
                .product(name: "TallyTesting", package: "TallyCore"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
