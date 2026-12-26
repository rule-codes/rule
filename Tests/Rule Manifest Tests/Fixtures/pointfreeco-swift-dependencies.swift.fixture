// swift-tools-version: 6.4

import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "pointfreeco-swift-dependencies",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Dependencies", targets: ["Dependencies"]),
        .library(name: "DependenciesMacros", targets: ["DependenciesMacros"]),
        .library(name: "DependenciesTestSupport", targets: ["DependenciesTestSupport"]),
    ],
    traits: [
        "Clocks",
        "CombineSchedulers",
        "Foundation",
        "FoundationNetworking",
        .default(enabledTraits: ["Clocks", "CombineSchedulers", "Foundation", "FoundationNetworking"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/dependency", branch: "main"),
        .package(url: "https://github.com/rule-codes/environment", branch: "main", traits: ["Dependency"]),
        .package(url: "https://github.com/rule-codes/clock", branch: "main", traits: ["Dependency"]),
        .package(url: "https://github.com/rule-codes/random", branch: "main", traits: ["Dependency"]),
        .package(url: "https://github.com/rule-codes/locale", branch: "main", traits: ["Dependency"]),
        .package(url: "https://github.com/rule-codes/time", branch: "main", traits: ["Dependency"]),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9562", branch: "main", traits: ["Dependency"]),
        .package(url: "https://github.com/rule-forks/pointfreeco-combine-schedulers", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-clocks", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-concurrency-extras", branch: "main"),
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-issue-reporting", branch: "main"),
        .package(url: "https://github.com/swiftlang/swift-syntax", "509.0.0"..<"605.0.0"),
    ],
    targets: [
        .target(
            name: "DependenciesTestObserver",
            dependencies: [
                .product(name: "IssueReporting", package: "pointfreeco-swift-issue-reporting")
            ]
        ),
        .target(
            name: "Dependencies SwiftUI"
        ),
        .target(
            name: "Dependencies",
            dependencies: [
                .target(
                    name: "Dependencies SwiftUI",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS])
                ),
                .product(name: "Dependency", package: "dependency"),
                .product(name: "Environment Dependency", package: "environment"),
                .product(name: "Clock Dependency", package: "clock"),
                .product(name: "Random Dependency", package: "random"),
                .product(
                    name: "Locale Dependency",
                    package: "locale",
                    condition: .when(traits: ["Foundation"])
                ),
                .product(
                    name: "Time Dependency",
                    package: "time",
                    condition: .when(traits: ["Foundation"])
                ),
                .product(name: "Time", package: "time", condition: .when(traits: ["Foundation"])),
                .product(name: "Time Foundation Integration", package: "time", condition: .when(traits: ["Foundation"])),
                .product(
                    name: "IETF RFC 9562 Dependency",
                    package: "ietf-rfc-9562",
                    condition: .when(traits: ["Foundation"])
                ),
                .product(
                    name: "Clocks",
                    package: "pointfreeco-swift-clocks",
                    condition: .when(traits: ["Clocks"])
                ),
                .product(
                    name: "CombineSchedulers",
                    package: "pointfreeco-combine-schedulers",
                    condition: .when(traits: ["CombineSchedulers"])
                ),
                .product(name: "ConcurrencyExtras", package: "pointfreeco-swift-concurrency-extras"),
                .product(name: "IssueReporting", package: "pointfreeco-swift-issue-reporting"),
            ]
        ),
        .target(
            name: "DependenciesTestSupport",
            dependencies: [
                .target(name: "Dependencies"),
                .product(name: "ConcurrencyExtras", package: "pointfreeco-swift-concurrency-extras"),
                .product(name: "IssueReportingTestSupport", package: "pointfreeco-swift-issue-reporting"),
            ]
        ),
        .testTarget(
            name: "DependenciesTests",
            dependencies: [
                .target(name: "Dependencies"),
                .target(name: "DependenciesTestSupport"),
                .product(name: "IssueReportingTestSupport", package: "pointfreeco-swift-issue-reporting"),
            ],
            exclude: ["Dependencies.xctestplan"]
        ),
        .target(
            name: "DependenciesMacros",
            dependencies: [
                .target(name: "DependenciesMacrosPlugin"),
                .product(name: "IssueReporting", package: "pointfreeco-swift-issue-reporting"),
            ]
        ),
        .macro(
            name: "DependenciesMacrosPlugin",
            dependencies: [
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

#if !os(macOS) && !os(WASI)
    package.products.append(
        .library(
            name: "DependenciesTestObserver",
            type: .dynamic,
            targets: ["DependenciesTestObserver"]
        )
    )
#endif

#if !os(WASI)
    package.dependencies.append(
        .package(url: "https://github.com/rule-forks/pointfreeco-swift-macro-testing", branch: "main")
    )
    package.targets.append(
        .testTarget(
            name: "DependenciesMacrosPluginTests",
            dependencies: [
                .target(name: "Dependencies"),
                .target(name: "DependenciesMacros"),
                .target(name: "DependenciesMacrosPlugin"),
                .product(name: "MacroTesting", package: "pointfreeco-swift-macro-testing"),
            ]
        )
    )
#endif

for target in package.targets where ![.system, .binary, .plugin, .macro, .test].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}

for target in package.targets where [.macro, .test].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("ImmutableWeakCaptures"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
        ]
}
