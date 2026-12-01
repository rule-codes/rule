// swift-tools-version: 6.4

import PackageDescription

let vendoredSourceSettings: [SwiftSetting] = [
    .enableExperimentalFeature("Lifetimes"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

let package = Package(
    name: "rule",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .executable(
            name: "institute",
            targets: ["Institute CLI"]
        ),
        .executable(
            name: "rule",
            targets: ["Rule CLI"]
        ),
        .executable(
            name: "institute-linter-runner",
            targets: ["Institute Linter Runner"]
        ),
        .library(
            name: "Linter Institute Rules",
            targets: ["Linter Institute Rules"]
        ),
        .library(
            name: "Institute Linter Rule Architecture",
            targets: ["Institute Linter Rule Architecture"]
        ),
        .library(
            name: "Institute Linter Rule Naming",
            targets: ["Institute Linter Rule Naming"]
        ),
        .library(
            name: "Institute Linter Rule Manifest",
            targets: ["Institute Linter Rule Manifest"]
        ),
        .library(
            name: "Institute Model",
            targets: ["Institute Model"]
        ),
        .library(
            name: "Institute Repository Policy",
            targets: ["Institute Repository Policy"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/ascii", branch: "main"),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/text", branch: "main", traits: ["Byte"]),
        .package(url: "https://github.com/rule-codes/shader-compiler", branch: "main"),
        .package(url: "https://github.com/rule-codes/linter", branch: "main"),
        .package(url: "https://github.com/rule-codes/linter-rules", branch: "main"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
        .package(
            url: "https://github.com/rule-codes/standard-library-extensions",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/async-fanout", branch: "main"),
        .package(url: "https://github.com/rule-codes/calendar-gregorian", branch: "main"),
        .package(url: "https://github.com/rule-codes/diagnostic", branch: "main"),
        .package(url: "https://github.com/rule-codes/lint", branch: "main"),
        .package(url: "https://github.com/rule-codes/source", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-3339", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4648", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-8601", branch: "main"),
        .package(url: "https://github.com/rule-codes/fips-180-4", branch: "main"),
        .package(url: "https://github.com/rule-codes/w3c-webassembly", branch: "main"),
        .package(url: "https://github.com/rule-codes/github-standard", branch: "main"),
        .package(url: "https://github.com/rule-codes/spm-standard", branch: "main"),
        .package(url: "https://github.com/rule-codes/xcode-standard", branch: "main"),
        .package(url: "https://github.com/rule-codes/arguments", branch: "main"),
        .package(url: "https://github.com/rule-codes/console", branch: "main"),
        .package(url: "https://github.com/rule-codes/environment", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main", traits: ["Threads"]),
        .package(url: "https://github.com/rule-codes/git", branch: "main"),
        .package(url: "https://github.com/rule-codes/github", branch: "main"),
        .package(url: "https://github.com/rule-codes/json", branch: "main"),
        .package(url: "https://github.com/rule-codes/kernel", branch: "main"),
        .package(url: "https://github.com/rule-codes/package-manager", branch: "main"),
        .package(url: "https://github.com/rule-codes/package", branch: "main"),
        .package(url: "https://github.com/rule-codes/path", branch: "main"),
        .package(url: "https://github.com/rule-codes/process", branch: "main"),
        .package(url: "https://github.com/rule-codes/threads", branch: "main"),
    ],
    targets: [
        .target(
            name: "Source Measurement",
            dependencies: [
                .product(name: "Source", package: "source"),
                .product(name: "Diagnostic", package: "diagnostic"),
                .product(name: "JSON", package: "json"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Profile",
            dependencies: [
                .target(name: "Source Measurement"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "JSON", package: "json"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Swift Format",
            dependencies: [
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source SwiftLint",
            dependencies: [
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .product(name: "JSON", package: "json"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Linter",
            dependencies: [
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .product(name: "JSON", package: "json"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Execution",
            dependencies: [
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .target(name: "Source Swift Format"),
                .target(name: "Source SwiftLint"),
                .target(name: "Source Linter"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Report",
            dependencies: [
                .target(name: "Source Measurement"), .target(name: "Source Profile"), .product(name: "JSON", package: "json"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Repair",
            dependencies: [
                .product(name: "Source", package: "source"),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .target(name: "Source Report"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "JSON", package: "json"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Institute Installation",
            dependencies: [
                .target(name: "Institute Model"),
                .product(name: "Environment", package: "environment"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "Process", package: "process"),
            ]
        ),
        .target(
            name: "Institute Model",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .product(name: "Async Fanout", package: "async-fanout"),
                .product(name: "Kernel", package: "kernel"),
            ]
        ),
        .target(
            name: "Institute Source Workspace",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute Model"),
                .target(name: "Institute Source Policy"),
                .product(name: "Byte", package: "byte"),
                .product(name: "File System", package: "file-system"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "Git", package: "git"),
                .target(name: "Source Measurement"),
                .product(name: "SPM Standard", package: "spm-standard"),
            ]
        ),
        .target(
            name: "Institute Source Policy",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute Model"),
                .product(name: "Byte", package: "byte"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .target(name: "Source Profile"),
            ]
        ),
        .target(
            name: "Institute CI Model",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute Model"),
            ]
        ),
        .target(
            name: "Institute CI Canon",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute CI Model"),
                .target(name: "Institute Model"),
                .product(name: "ASCII", package: "ascii"),
            ]
        ),
        .target(
            name: "Institute CI Contract",
            dependencies: [
                .target(name: "Institute CI Model"),
                .target(name: "Institute Model"),
                .product(name: "Byte", package: "byte"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "File System", package: "file-system"),
                .product(name: "JSON", package: "json"),
                .product(name: "Process", package: "process"),
            ]
        ),
        .target(
            name: "Institute CI Workflow",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute CI Model"),
                .target(name: "Institute Model"),
            ]
        ),
        .target(
            name: "Institute CI Inventory",
            dependencies: [
                .product(name: "JSON", package: "json"),
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute CI Model"),
                .target(name: "Institute CI Workflow"),
                .target(name: "Institute Model"),
                .product(name: "File System", package: "file-system"),
            ]
        ),
        .target(
            name: "Institute CI Validation",
            dependencies: [
                .target(name: "Institute CI Canon"),
                .target(name: "Institute CI Inventory"),
                .target(name: "Institute CI Model"),
                .target(name: "Institute CI Workflow"),
                .target(name: "Institute Model"),
                .product(name: "ASCII", package: "ascii"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Environment", package: "environment"),
                .product(name: "File System", package: "file-system"),
                .product(name: "GitHub Standard", package: "github-standard"),
                .product(name: "JSON", package: "json"),
                .product(name: "Package Manager", package: "package-manager"),
                .product(name: "Process", package: "process"),
                .product(
                    name: "Standard Library Extensions",
                    package: "standard-library-extensions"
                ),
            ]
        ),
        .target(
            name: "Institute Repository Policy",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .product(name: "ISO 8601", package: "iso-8601"),
                .target(name: "Institute Model"),
                .product(name: "Byte", package: "byte"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "File System", package: "file-system"),
                .product(name: "JSON", package: "json"),
                .product(name: "Package Manager", package: "package-manager"),
            ]
        ),
        .target(
            name: "Institute Source Profile",
            dependencies: [
                .target(name: "Institute Model"),
                .target(name: "Institute Source Policy"),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
            ]
        ),
        .target(
            name: "Institute Source",
            dependencies: [
                .product(name: "Environment", package: "environment"),
                .product(name: "GitHub Standard", package: "github-standard"),
                .product(name: "Byte", package: "byte"),
                .product(name: "JSON", package: "json"),
                .target(name: "Institute Model"),
                .target(name: "Institute Source Policy"),
                .target(name: "Institute Source Profile"),
                .target(name: "Institute Source Workspace"),
                .product(name: "Async Fanout", package: "async-fanout"),
                .product(name: "File System", package: "file-system"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "Process", package: "process"),
                .target(name: "Source Execution"),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .target(name: "Source Repair"),
                .target(name: "Source Linter"),
                .target(name: "Source Report"),
                .target(name: "Source Swift Format"),
                .target(name: "Source SwiftLint"),
                .product(name: "Thread Pool", package: "threads"),
            ]
        ),
        .testTarget(
            name: "Institute Tests",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute Installation"),
                .target(name: "Institute Model"),
                .target(name: "Institute Source"),
                .target(name: "Institute Source Policy"),
                .target(name: "Institute Source Profile"),
                .target(name: "Institute Source Workspace"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "JSON", package: "json"),
                .target(name: "Source Execution"),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .target(name: "Source Repair"),
                .target(name: "Source Report"),
                .target(name: "Source Swift Format"),
                .target(name: "Source SwiftLint"),
                .product(name: "Xcode Workspace Standard", package: "xcode-standard"),
            ],
            path: "Tests/Institute Tests"
        ),
        .testTarget(
            name: "Institute CI Model Tests",
            dependencies: [.target(name: "Institute CI Model")]
        ),
        .testTarget(
            name: "Institute CI Canon Tests",
            dependencies: [.product(name: "GitHub Standard", package: "github-standard"), .target(name: "Institute CI Canon")]
        ),
        .testTarget(
            name: "Institute CI Workflow Tests",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute CI Model"),
                .target(name: "Institute CI Workflow"),
            ]
        ),
        .testTarget(
            name: "Institute Repository Policy Tests",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute Repository Policy"),
                .target(name: "Institute Model"),
                .product(name: "JSON", package: "json"),
                .product(name: "Package Manager", package: "package-manager"),
            ]
        ),
        .testTarget(
            name: "Institute Source Policy Tests",
            dependencies: [
                .product(name: "JSON", package: "json"),
                .target(name: "Institute Source Policy"),
                .target(name: "Institute Model"),
                .target(name: "Source Profile"),
            ]
        ),
        .testTarget(
            name: "Institute CI Inventory Tests",
            dependencies: [.product(name: "GitHub Standard", package: "github-standard"), .target(name: "Institute CI Inventory")]
        ),
        .testTarget(
            name: "Institute CI Validation Tests",
            dependencies: [
                .product(name: "Path", package: "path"),
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute CI Inventory"),
                .target(name: "Institute CI Validation"),
                .target(name: "Institute Model"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Process", package: "process"),
            ],
            exclude: ["Fixtures"]
        ),
        .target(
            name: "Institute GitHub",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute Model"),
                .product(name: "Byte", package: "byte"),
                .product(name: "File System", package: "file-system"),
                .product(name: "JSON", package: "json"),
                .product(name: "Process", package: "process"),
                .product(name: "RFC 4648", package: "ietf-rfc-4648"),
            ]
        ),
        .target(
            name: "Institute Shader",
            dependencies: [
                .target(name: "Institute Model"),
                .product(name: "Byte", package: "byte"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "Process", package: "process"),
                .product(name: "Shader Compiler", package: "shader-compiler"),
                .product(name: "W3C WebAssembly", package: "w3c-webassembly"),
            ]
        ),
        .target(
            name: "Institute Composition",
            dependencies: [
                .target(name: "Institute Model"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Package Manager", package: "package-manager"),
            ]
        ),
        .testTarget(
            name: "Institute Composition Tests",
            dependencies: [
                .target(name: "Institute Composition"),
                .target(name: "Institute Model"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Package Manager", package: "package-manager"),
            ]
        ),
        .target(
            name: "Institute Version",
            dependencies: [
                .target(name: "Institute GitHub"),
                .target(name: "Institute Model"),
                .product(name: "Byte", package: "byte"),
                .product(name: "JSON", package: "json"),
            ]
        ),
        .testTarget(
            name: "Institute Version Tests",
            dependencies: [
                .target(name: "Institute Model"),
                .target(name: "Institute Repository Policy"),
                .target(name: "Institute Version"),
            ]
        ),
        .target(
            name: "Institute Planner",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute GitHub"),
                .target(name: "Institute Installation"),
                .target(name: "Institute Model"),
                .target(name: "Institute Repository Policy"),
                .target(name: "Source Report"),
                .product(name: "Byte", package: "byte"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "JSON", package: "json"),
                .product(name: "Process", package: "process"),
            ]
        ),
        .target(
            name: "Institute Command",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .product(name: "ISO 8601", package: "iso-8601"),
                .target(name: "Institute CI Canon"),
                .target(name: "Institute CI Contract"),
                .target(name: "Institute CI Model"),
                .target(name: "Institute CI Validation"),
                .target(name: "Institute Composition"),
                .target(name: "Institute GitHub"),
                .target(name: "Institute Installation"),
                .target(name: "Institute Model"),
                .target(name: "Institute Planner"),
                .target(name: "Institute Repository Policy"),
                .target(name: "Institute Shader"),
                .target(name: "Institute Source"),
                .target(name: "Institute Source Policy"),
                .target(name: "Institute Source Workspace"),
                .target(name: "Institute Version"),
                .target(name: "Source Measurement"),
                .target(name: "Source Report"),
                .product(name: "Async Fanout", package: "async-fanout"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Calendar Gregorian", package: "calendar-gregorian"),
                .product(name: "Command", package: "arguments"),
                .product(name: "Command Schema", package: "arguments"),
                .product(name: "Console", package: "console"),
                .product(name: "Environment", package: "environment"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "GitHub App", package: "github"),
                .product(name: "JSON", package: "json"),
                .product(name: "Package Manager", package: "package-manager"),
                .product(name: "Path", package: "path"),
                .product(name: "Process", package: "process"),
                .product(name: "RFC 3339", package: "ietf-rfc-3339"),
                .product(name: "Thread Pool", package: "threads"),
                .product(name: "Time", package: "time"),
            ]
        ),
        .executableTarget(
            name: "Institute CLI",
            dependencies: [
                .target(name: "Institute Command"),
                .target(name: "Institute Model"),
                .product(name: "Command", package: "arguments"),
            ]
        ),
        .executableTarget(
            name: "Rule CLI",
            dependencies: [
                .target(name: "Institute Command"),
                .target(name: "Institute Model"),
                .product(name: "Command", package: "arguments"),
            ]
        ),
        .testTarget(
            name: "Institute Planner Tests",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .target(name: "Institute Model"),
                .target(name: "Institute Planner"),
                .target(name: "Source Report"),
                .product(name: "Byte", package: "byte"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "JSON", package: "json"),
            ]
        ),
        .testTarget(
            name: "Institute Command Tests",
            dependencies: [
                .product(name: "GitHub Standard", package: "github-standard"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "ISO 8601", package: "iso-8601"),
                .product(name: "File System", package: "file-system"),
                .target(name: "Institute CI Canon"),
                .target(name: "Institute CI Model"),
                .target(name: "Institute CI Validation"),
                .target(name: "Institute Command"),
                .target(name: "Institute Model"),
                .target(name: "Institute Repository Policy"),
                .target(name: "Institute Source Policy"),
                .target(name: "Institute Version"),
                .target(name: "Source Report"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Command", package: "arguments"),
                .product(name: "JSON", package: "json"),
                .product(name: "Package Manager", package: "package-manager"),
            ],
            resources: [.process("Repository/Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)

let linterRuleTargets: [Target] = [
    .target(
        name: "Institute Linter Rule Architecture",
        dependencies: [
            .target(name: "Institute Model"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Institute Linter Rule Manifest"),
            .product(name: "Package", package: "package"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Naming",
        dependencies: [
            .product(name: "Byte", package: "byte"),
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Foundation",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Framework",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Byte",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Conformance",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Closure",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Idiom",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Manifest",
        dependencies: [
            .target(name: "Institute Model"),
            .product(name: "File System", package: "file-system"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rules"),
            .product(name: "Package", package: "package"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
            .product(name: "SPM Standard", package: "spm-standard"),
            .product(name: "Byte", package: "byte"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Memory",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Platform",
        dependencies: [
            .target(name: "Institute Model"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Institute Linter Rule Manifest"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Structure",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .target(name: "Institute Linter Rule Manifest"),
            .product(name: "Linter Rule Structure", package: "linter-rules"),
            .product(name: "Cardinal", package: "cardinal"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Testing",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .target(name: "Institute Linter Rule Manifest"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Throws",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Try",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Unchecked",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule RawValue",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Institute Linter Rule Cardinal",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
            .product(name: "SwiftOperators", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Linter Institute Rules",
        dependencies: [
            .target(name: "Institute Model"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Institute Linter Rule Architecture"),
            .target(name: "Institute Linter Rule Naming"),
            .target(name: "Institute Linter Rule Foundation"),
            .target(name: "Institute Linter Rule Framework"),
            .target(name: "Institute Linter Rule Byte"),
            .target(name: "Institute Linter Rule Conformance"),
            .target(name: "Institute Linter Rule Closure"),
            .target(name: "Institute Linter Rule Idiom"),
            .target(name: "Institute Linter Rule Manifest"),
            .target(name: "Institute Linter Rule Memory"),
            .target(name: "Institute Linter Rule Platform"),
            .target(name: "Institute Linter Rule Structure"),
            .target(name: "Institute Linter Rule Testing"),
            .target(name: "Institute Linter Rule Throws"),
            .target(name: "Institute Linter Rule Try"),
            .target(name: "Institute Linter Rule Unchecked"),
            .target(name: "Institute Linter Rule RawValue"),
            .target(name: "Institute Linter Rule Cardinal"),
            .product(name: "Linter Rules", package: "linter-rules"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Architecture Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Architecture"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "Package", package: "package"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Naming Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Naming"),
            .product(name: "Linter", package: "linter"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "Text", package: "text"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Foundation Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Foundation"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Framework Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Framework"),
            .product(name: "Linter Rule Testing", package: "linter-rules"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Byte Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Byte"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Closure Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Closure"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Idiom Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Idiom"),
            .product(name: "Linter", package: "linter"),
            .product(name: "Linter Rule Testing", package: "linter-rules"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "Text", package: "text"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Manifest Tests",
        dependencies: [
            .product(name: "GitHub Standard", package: "github-standard"),
            .target(name: "Institute Model"),
            .target(name: "Institute Linter Rule Manifest"),
            .product(name: "Linter Rule Scope", package: "linter-rules"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Memory Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Memory"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Platform Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Platform"),
            .product(name: "Linter Rule Testing", package: "linter-rules"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Structure Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Structure"),
            .product(name: "Linter Rule Structure", package: "linter-rules"),
            .product(name: "Linter Rule Testing", package: "linter-rules"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Testing Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Testing"),
            .product(name: "Linter Rule Testing", package: "linter-rules"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "Text", package: "text"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Throws Tests",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter", package: "linter"),
            .target(name: "Institute Linter Rule Throws"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Try Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Try"),
            .product(name: "Linter", package: "linter"),
            .product(name: "Byte", package: "byte"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Unchecked Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Unchecked"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule RawValue Tests",
        dependencies: [
            .target(name: "Institute Linter Rule RawValue"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Rule Cardinal Tests",
        dependencies: [
            .target(name: "Institute Linter Rule Cardinal"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Linter Institute Rules Tests",
        dependencies: [
            .target(name: "Linter Institute Rules"),
            .product(name: "Linter Rules", package: "linter-rules"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
        ]
    ),
    .target(
        name: "Primitives Linter Rule Tower",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Linter Primitives Rules",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .target(name: "Primitives Linter Rule Tower"),
            .target(name: "Linter Institute Rules"),
        ]
    ),
    .testTarget(
        name: "Linter Primitives Rules Tests",
        dependencies: [
            .target(name: "Linter Primitives Rules"),
            .product(name: "Lint", package: "lint"),
        ]
    ),
    .testTarget(
        name: "Primitives Linter Rule Tower Tests",
        dependencies: [
            .target(name: "Primitives Linter Rule Tower"),
            .product(name: "Linter Rules Test Support", package: "linter-rules"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Linter Standards Rules",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .target(name: "Linter Institute Rules"),
            .target(name: "Institute Linter Rule Naming"),
            .target(name: "Institute Linter Rule Structure"),
        ]
    ),
    .testTarget(
        name: "Linter Standards Rules Tests",
        dependencies: [
            .target(name: "Linter Standards Rules"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Linter Institute Rules"),
            .target(name: "Institute Linter Rule Naming"),
            .target(name: "Institute Linter Rule Structure"),
            .target(name: "Institute Linter Rule Testing"),
        ]
    ),
    .target(
        name: "Institute Linter Catalog",
        dependencies: [
            .target(name: "Institute Model"),
            .product(name: "Byte", package: "byte"),
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Institute Linter Catalog Tests",
        dependencies: [
            .product(name: "GitHub Standard", package: "github-standard"),
            .target(name: "Institute Linter Catalog"),
            .target(name: "Institute Linter Rule Naming"),
            .target(name: "Institute Model"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Linter Institute Rules"),
            .target(name: "Linter Primitives Rules"),
            .target(name: "Linter Standards Rules"),
        ]
    ),
    .executableTarget(
        name: "Institute Linter Runner",
        dependencies: [
            .product(name: "GitHub Standard", package: "github-standard"),
            .product(name: "Linter", package: "linter"),
            .target(name: "Institute Linter Catalog"),
            .target(name: "Linter Institute Rules"),
            .target(name: "Linter Primitives Rules"),
            .target(name: "Linter Standards Rules"),
            .target(name: "Institute Model"),
            .target(name: "Institute Repository Policy"),
            .product(name: "Environment", package: "environment"),
            .product(name: "Console", package: "console"),
            .product(name: "Process", package: "process"),
        ]
    ),
]
for target in linterRuleTargets {
    target.swiftSettings = vendoredSourceSettings + [.treatAllWarnings(as: .error)]
}
package.targets += linterRuleTargets
for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
        ]
}
