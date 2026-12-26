// swift-tools-version: 6.4

import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "sql",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "SQL", targets: ["SQL"]),
        .library(name: "SQL Macros", targets: ["SQL Macros"]),
        .library(name: "SQL Foundation Integration", targets: ["SQL Foundation Integration"]),
        .library(name: "SQL Migrations", targets: ["SQL Migrations"]),
        .library(name: "SQL Revision", targets: ["SQL Revision"]),
        .library(name: "SQL Interface", targets: ["SQL Interface"]),
        .library(name: "SQL Test Support", targets: ["SQL Test Support"]),
        .library(name: "SQL Test", targets: ["SQL Test"]),
    ],
    traits: [
        .trait(name: "Tagged", description: "SQL conformances for Tagged"),
        .trait(name: "ISO_639", description: "SQL conformances for ISO 639 language codes"),
        .trait(name: "IETF_RFC_3986", description: "SQL conformances for RFC 3986 URIs"),
        .trait(name: "IETF_RFC_9110", description: "SQL conformances for RFC 9110 header fields, stored as their field lines"),
        .trait(name: "Slug", description: "SQL conformances for a slug"),
        .trait(name: "Decimal", description: "SQL conformances for a decimal of the 128-bit interchange format, stored as its text"),
        .trait(name: "ISO_4217", description: "SQL conformances for ISO 4217 currency codes"),
        .trait(name: "NIST_FIPS_180", description: "SQL conformances for a FIPS 180-4 digest, stored as its lowercase hex"),
        .trait(name: "JSON", description: "The JSON coding of a page of rows"),
        .trait(name: "Interface", description: "SQL Interface: an interface answered over a database, each operation by one transaction"),
        .trait(name: "Test", description: "SQL Test: the snapshot strategies of a statement, an expression and the rows a query returns, over the package snapshot"),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/algebra", branch: "main", traits: [.defaults, "Syntax"]),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/cache", branch: "main"),
        .package(url: "https://github.com/rule-codes/nist-fips-180", branch: "main"),
        .package(url: "https://github.com/rule-codes/order", branch: "main"),
        .package(url: "https://github.com/rule-codes/ordinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/ownership", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9075-11", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9075-2", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9075-3", branch: "main", traits: ["Interface"]),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9562", branch: "main"),
        .package(url: "https://github.com/rule-codes/interface", branch: "main"),
        .package(url: "https://github.com/rule-codes/compiler", branch: "main"),
        .package(url: "https://github.com/rule-codes/either", branch: "main"),
        .package(url: "https://github.com/rule-codes/optic", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-639", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-3986", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9110", branch: "main"),
        .package(url: "https://github.com/rule-codes/slug", branch: "main"),
        .package(url: "https://github.com/rule-codes/decimal", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-4217", branch: "main"),
        .package(url: "https://github.com/rule-codes/json", branch: "main"),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
        .package(url: "https://github.com/rule-codes/tagged", branch: "main"),
        .package(url: "https://github.com/rule-codes/snapshot", branch: "main"),
        .package(url: "https://github.com/rule-codes/test-runner", branch: "main", traits: ["SwiftSyntax"]),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
    ],
    targets: [
        .target(
            name: "SQL",
            dependencies: [
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "ISO 9075-3", package: "iso-9075-3"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Order", package: "order"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 9562", package: "ietf-rfc-9562"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Either", package: "either"),
                .product(name: "Optic", package: "optic"),
                .product(name: "ISO 639", package: "iso-639", condition: .when(traits: ["ISO_639"])),
                .product(name: "IETF RFC 3986", package: "ietf-rfc-3986", condition: .when(traits: ["IETF_RFC_3986"])),
                .product(name: "IETF RFC 9110", package: "ietf-rfc-9110", condition: .when(traits: ["IETF_RFC_9110"])),
                .product(name: "Slug", package: "slug", condition: .when(traits: ["Slug"])),
                .product(name: "Decimal", package: "decimal", condition: .when(traits: ["Decimal"])),
                .product(name: "ISO 4217", package: "iso-4217", condition: .when(traits: ["ISO_4217"])),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["NIST_FIPS_180"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["JSON"])),
                .product(name: "Product Macro", package: "product"),
            ]
        ),
        .macro(
            name: "SQL Macros Implementation",
            dependencies: [
                .product(name: "Algebra Shape Syntax", package: "algebra"),
                .product(name: "SwiftBasicFormat", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftDiagnostics", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
            ]
        ),
        .target(
            name: "SQL Macros",
            dependencies: [
                .target(name: "SQL"),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "Optic", package: "optic"),
                .target(name: "SQL Macros Implementation"),
            ]
        ),
        .target(
            name: "SQL Foundation Integration",
            dependencies: [
                .target(name: "SQL"),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 9562", package: "ietf-rfc-9562"),
            ]
        ),
        .target(
            name: "SQL Migrations",
            dependencies: [
                .target(name: "SQL"),
                .product(name: "ISO 9075-3", package: "iso-9075-3"),
                .product(name: "NIST FIPS 180", package: "nist-fips-180"),
                .product(name: "Byte", package: "byte"),
            ]
        ),
        .target(
            name: "SQL Revision",
            dependencies: [
                .target(name: "SQL"),
                .product(name: "ISO 9075-3", package: "iso-9075-3"),
                .product(name: "Cache", package: "cache"),
                .product(name: "Cardinal", package: "cardinal"),
            ]
        ),
        .target(
            name: "SQL Interface",
            dependencies: [
                .target(name: "SQL"),
                .product(name: "Interface", package: "interface", condition: .when(traits: ["Interface"])),
                .product(name: "ISO 9075-3", package: "iso-9075-3", condition: .when(traits: ["Interface"])),
            ]
        ),
        .target(
            name: "SQL Test Support",
            dependencies: [
                .target(name: "SQL"),
                .target(name: "SQL Macros"),
                .target(name: "SQL Migrations"),
                .target(name: "SQL Revision"),
                .product(name: "ISO 9075-11 Test Support", package: "iso-9075-11"),
                .product(name: "Byte Test Support", package: "byte"),
                .product(name: "Time Test Support", package: "time"),
                .product(name: "IETF RFC 9562 Test Support", package: "ietf-rfc-9562"),
            ]
        ),
        .target(
            name: "SQL Test",
            dependencies: [
                .target(name: "SQL"),
                .product(name: "Snapshot", package: "snapshot"),
            ]
        ),
        .testTarget(
            name: "SQL Tests",
            dependencies: [
                .target(name: "SQL"),
                .product(name: "Cardinal", package: "cardinal"),
                .target(name: "SQL Macros"),
                .target(name: "SQL Revision"),
                .target(name: "SQL Test Support"),
                .target(name: "SQL Test"),
                .product(name: "Optic", package: "optic"),
                .product(name: "Order", package: "order"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 9562", package: "ietf-rfc-9562"),
                .product(name: "ISO 639", package: "iso-639", condition: .when(traits: ["ISO_639"])),
                .product(name: "IETF RFC 3986", package: "ietf-rfc-3986", condition: .when(traits: ["IETF_RFC_3986"])),
                .product(name: "IETF RFC 9110", package: "ietf-rfc-9110", condition: .when(traits: ["IETF_RFC_9110"])),
                .product(name: "Slug", package: "slug", condition: .when(traits: ["Slug"])),
                .product(name: "Decimal", package: "decimal", condition: .when(traits: ["Decimal"])),
                .product(name: "ISO 4217", package: "iso-4217", condition: .when(traits: ["ISO_4217"])),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["NIST_FIPS_180"])),
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Tagged"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["JSON"])),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "ISO 9075-3", package: "iso-9075-3"),
                .product(name: "ISO 9075-11", package: "iso-9075-11"),
                .product(name: "Test Runner Inline Snapshot", package: "test-runner"),
                .product(name: "Test Runner Apple Testing Bridge", package: "test-runner"),
                .product(name: "Compiler Test Support", package: "compiler"),
            ],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "SQL Foundation Integration Tests",
            dependencies: [
                .target(name: "SQL"),
                .target(name: "SQL Foundation Integration"),
                .target(name: "SQL Test Support"),
                .product(name: "Byte", package: "byte"),
                .product(name: "ISO 9075-2", package: "iso-9075-2"),
                .product(name: "IETF RFC 9562", package: "ietf-rfc-9562"),
                .product(name: "Time", package: "time"),
            ]
        ),
        .testTarget(
            name: "SQL Interface Tests",
            dependencies: [
                .target(name: "SQL"),
                .target(name: "SQL Interface"),
                .target(name: "SQL Test Support"),
                .product(name: "Interface", package: "interface", condition: .when(traits: ["Interface"])),
                .product(name: "ISO 9075-3", package: "iso-9075-3"),
            ]
        ),
        .testTarget(
            name: "SQL Migrations Tests",
            dependencies: [
                .target(name: "SQL"),
                .target(name: "SQL Migrations"),
                .target(name: "SQL Test Support"),
                .product(name: "ISO 9075-3", package: "iso-9075-3"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 9562", package: "ietf-rfc-9562"),
            ]
        ),
        .testTarget(
            name: "SQL Macros Tests",
            dependencies: [
                .target(name: "SQL Macros Implementation"),
                .product(name: "SwiftDiagnostics", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacrosGenericTestSupport", package: "swift-syntax"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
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
