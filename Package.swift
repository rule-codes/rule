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
            name: "rule",
            targets: ["Rule CLI"]
        ),
        .library(
            name: "Linter Rule Rules",
            targets: ["Linter Rule Rules"]
        ),
        .library(
            name: "Linter Product Rules",
            targets: ["Linter Product Rules"]
        ),
        .library(
            name: "Rule Linter Rule Architecture",
            targets: ["Rule Linter Rule Architecture"]
        ),
        .library(
            name: "Rule Linter Rule Naming",
            targets: ["Rule Linter Rule Naming"]
        ),
        .library(
            name: "Rule Linter Rule Manifest",
            targets: ["Rule Linter Rule Manifest"]
        ),
        .library(
            name: "Rule Linter Rule SQL",
            targets: ["Rule Linter Rule SQL"]
        ),
        .library(
            name: "Rule",
            targets: ["Rule"]
        ),
        .library(
            name: "Rule Repository Policy",
            targets: ["Rule Repository Policy"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/ascii", branch: "main"),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/lexer", branch: "main"),
        .package(url: "https://github.com/rule-codes/yaml", branch: "main"),
        .package(url: "https://github.com/rule-codes/yaml-org-yaml", branch: "main"),
        .package(url: "https://github.com/rule-codes/text", branch: "main", traits: ["Byte"]),
        .package(url: "https://github.com/rule-codes/tagged", branch: "main"),
        .package(url: "https://github.com/rule-codes/shader-compiler", branch: "main"),
        .package(url: "https://github.com/rule-codes/linter", branch: "main"),
        .package(url: "https://github.com/rule-codes/linter-rule", branch: "main"),
        .package(url: "https://github.com/rule-codes/compiler", branch: "main"),
        .package(url: "https://github.com/rule-codes/compiler-symbol-graph", branch: "main"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
        .package(
            url: "https://github.com/rule-codes/standard-library-extensions",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/async", branch: "main"),
        .package(url: "https://github.com/rule-codes/diagnostic", branch: "main"),
        .package(url: "https://github.com/rule-codes/lint", branch: "main"),
        .package(url: "https://github.com/rule-codes/source", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4648", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-8601", branch: "main"),
        .package(url: "https://github.com/rule-codes/nist-fips-180-4", branch: "main"),
        .package(url: "https://github.com/rule-codes/object-code", branch: "main"),
        .package(url: "https://github.com/rule-codes/w3c-webassembly", branch: "main"),
        .package(url: "https://github.com/rule-codes/github", branch: "main"),
        .package(url: "https://github.com/rule-codes/command", branch: "main"),
        .package(url: "https://github.com/rule-codes/console", branch: "main"),
        .package(url: "https://github.com/rule-codes/environment", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main", traits: ["Threads"]),
        .package(url: "https://github.com/rule-codes/git", branch: "main"),
        .package(url: "https://github.com/rule-codes/json", branch: "main"),
        .package(url: "https://github.com/rule-codes/kernel", branch: "main"),
        .package(url: "https://github.com/rule-codes/package-manager", branch: "main"),
        .package(url: "https://github.com/rule-codes/package", branch: "main"),
        .package(url: "https://github.com/rule-codes/path", branch: "main"),
        .package(url: "https://github.com/rule-codes/process", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
    ],
    targets: [
        .target(
            name: "Source Measurement",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "Source", package: "source"),
                .product(name: "Diagnostic", package: "diagnostic"),
                .product(name: "JSON", package: "json"),
                .product(name: "JSON Macros", package: "json"),
                .product(name: "Lint", package: "lint"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Profile",
            dependencies: [
                .target(name: "Source Measurement"),
                .product(name: "FIPS 180-4", package: "nist-fips-180-4"),
                .product(name: "JSON", package: "json"),
                .product(name: "JSON Macros", package: "json"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Swift Format",
            dependencies: [
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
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
                .product(name: "File System", package: "file-system"),
                .product(name: "JSON", package: "json"),
                .product(name: "Lint", package: "lint"),
                .product(name: "Linter", package: "linter"),
                .product(name: "Path", package: "path"),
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
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .product(name: "JSON", package: "json"),
                .product(name: "JSON Macros", package: "json"),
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
                .product(name: "FIPS 180-4", package: "nist-fips-180-4"),
                .product(name: "JSON", package: "json"),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Rule",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .product(name: "Async Fanout", package: "async"),
                .product(name: "JSON", package: "json"),
                .product(name: "Kernel System", package: "kernel"),
            ]
        ),
        .target(
            name: "Rule Source Workspace",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .target(name: "Rule"),
                .target(name: "Rule Source Policy"),
                .product(name: "Byte", package: "byte"),
                .product(name: "File System", package: "file-system"),
                .product(name: "FIPS 180-4", package: "nist-fips-180-4"),
                .product(name: "Git", package: "git"),
                .target(name: "Source Measurement"),
                .product(name: "Package Manager Model", package: "package-manager"),
            ]
        ),
        .target(
            name: "Rule Source Policy",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte"),
                .product(name: "FIPS 180-4", package: "nist-fips-180-4"),
                .target(name: "Source Profile"),
            ]
        ),
        .target(
            name: "Rule CI Canon",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .target(name: "Rule"),
                .product(name: "ASCII", package: "ascii"),
            ]
        ),
        .target(
            name: "Rule CI Workflow",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .product(name: "Lexer", package: "lexer"),
                .target(name: "Rule"),
                .product(name: "Text", package: "text"),
                .product(name: "YAML", package: "yaml"),
                .product(name: "YAML YAML", package: "yaml-org-yaml"),
            ]
        ),
        .target(
            name: "Rule CI Validation",
            dependencies: [
                .target(name: "Rule CI Workflow"),
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Environment", package: "environment"),
                .product(name: "File System", package: "file-system"),
                .product(name: "GitHub", package: "github"),
                .product(name: "Process", package: "process"),
                .product(
                    name: "Standard Library Extensions",
                    package: "standard-library-extensions"
                ),
            ]
        ),
        .target(
            name: "Rule Repository Policy",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .product(name: "ISO 8601", package: "iso-8601"),
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte"),
                .product(name: "FIPS 180-4", package: "nist-fips-180-4"),
                .product(name: "File System", package: "file-system"),
                .product(name: "JSON", package: "json"),
                .product(name: "Package Manager", package: "package-manager"),
            ]
        ),
        .target(
            name: "Rule Source Profile",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .product(name: "Lint", package: "lint"),
                .product(name: "Linter", package: "linter"),
                .target(name: "Linter Primitives Rules"),
                .target(name: "Linter Product Rules"),
                .target(name: "Linter Rule Rules"),
                .target(name: "Linter Standards Rules"),
                .target(name: "Rule"),
                .target(name: "Rule Source Policy"),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
            ]
        ),
        .target(
            name: "Rule Source",
            dependencies: [
                .product(name: "Environment", package: "environment"),
                .product(name: "GitHub", package: "github"),
                .product(name: "Byte", package: "byte"),
                .product(name: "JSON", package: "json"),
                .target(name: "Rule"),
                .target(name: "Rule Source Policy"),
                .target(name: "Rule Source Profile"),
                .target(name: "Rule Source Workspace"),
                .product(name: "Async Fanout", package: "async"),
                .product(name: "File System", package: "file-system"),
                .product(name: "FIPS 180-4", package: "nist-fips-180-4"),
                .product(name: "Process", package: "process"),
                .target(name: "Source Execution"),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .target(name: "Source Repair"),
                .target(name: "Source Linter"),
                .target(name: "Source Report"),
                .target(name: "Source Swift Format"),
                .target(name: "Source SwiftLint"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "Thread", package: "thread"),
            ]
        ),
        .testTarget(
            name: "Rule Tests",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .target(name: "Rule"),
                .target(name: "Rule Source"),
                .target(name: "Rule Source Policy"),
                .target(name: "Rule Source Profile"),
                .target(name: "Rule Source Workspace"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "JSON", package: "json"),
                .target(name: "Source Execution"),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .target(name: "Source Repair"),
                .target(name: "Source Report"),
                .target(name: "Source Linter"),
                .target(name: "Source Swift Format"),
                .target(name: "Source SwiftLint"),
            ],
            path: "Tests/Rule Tests"
        ),
        .testTarget(
            name: "Rule CI Canon Tests",
            dependencies: [.product(name: "GitHub", package: "github"), .target(name: "Rule CI Canon")]
        ),
        .testTarget(
            name: "Rule CI Workflow Tests",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .target(name: "Rule"),
                .target(name: "Rule CI Workflow"),
            ]
        ),
        .testTarget(
            name: "Rule Repository Policy Tests",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .target(name: "Rule Repository Policy"),
                .target(name: "Rule"),
                .product(name: "JSON", package: "json"),
                .product(name: "Package Manager", package: "package-manager"),
            ]
        ),
        .testTarget(
            name: "Rule Source Policy Tests",
            dependencies: [
                .product(name: "JSON", package: "json"),
                .target(name: "Rule Source Policy"),
                .target(name: "Rule"),
                .target(name: "Source Profile"),
            ]
        ),
        .testTarget(
            name: "Rule CI Validation Tests",
            dependencies: [
                .product(name: "Path", package: "path"),
                .product(name: "GitHub", package: "github"),
                .target(name: "Rule CI Validation"),
                .target(name: "Rule"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Process", package: "process"),
            ],
            exclude: ["Fixtures"]
        ),
        .target(
            name: "Rule GitHub",
            dependencies: [
                .product(name: "GitHub", package: "github"),
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte"),
                .product(name: "File System", package: "file-system"),
                .product(name: "JSON", package: "json"),
                .product(name: "Process", package: "process"),
                .product(name: "IETF RFC 4648", package: "ietf-rfc-4648"),
            ]
        ),
        .target(
            name: "Rule Shader",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "Process", package: "process"),
                .product(name: "Shader Compiler", package: "shader-compiler"),
                .product(name: "W3C WebAssembly", package: "w3c-webassembly"),
            ]
        ),
        .target(
            name: "Rule Composition",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "File System", package: "file-system"),
                .product(name: "JSON", package: "json"),
                .product(name: "Package Manager", package: "package-manager"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "Rule Composition Tests",
            dependencies: [
                .target(name: "Rule Composition"),
                .target(name: "Rule"),
                .product(name: "File System", package: "file-system"),
                .product(name: "JSON", package: "json"),
                .product(name: "Package Manager", package: "package-manager"),
            ]
        ),
        .target(
            name: "Rule Sweep",
            dependencies: [
                .target(name: "Rule Composition"),
                .target(name: "Rule"),
                .product(name: "JSON", package: "json"),
            ]
        ),
        .testTarget(
            name: "Rule Sweep Tests",
            dependencies: [
                .target(name: "Rule Composition"),
                .target(name: "Rule"),
                .target(name: "Rule Sweep"),
                .product(name: "JSON", package: "json"),
            ]
        ),
        .target(
            name: "Rule Counted",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "Rule Counted Tests",
            dependencies: [
                .target(name: "Rule Counted"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Conformance",
            dependencies: [
                .target(name: "Rule"),
                .target(name: "Rule Counted"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "Rule Conformance Tests",
            dependencies: [
                .target(name: "Rule Conformance"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Coverage",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "JSON", package: "json"),
            ]
        ),
        .testTarget(
            name: "Rule Coverage Tests",
            dependencies: [
                .target(name: "Rule Coverage"),
                .target(name: "Rule"),
                .product(name: "JSON", package: "json"),
            ]
        ),
        .target(
            name: "Rule Readme",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "JSON", package: "json"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "Rule Readme Tests",
            dependencies: [
                .target(name: "Rule Readme"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Usage",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "Compiler", package: "compiler"),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "Rule Usage Tests",
            dependencies: [
                .target(name: "Rule Usage"),
                .target(name: "Rule"),
                .product(name: "Compiler", package: "compiler"),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph"),
            ]
        ),
        .target(
            name: "Rule Rename",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "File System", package: "file-system"),
                .target(name: "Rule"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Text", package: "text"),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "Rule Rename Tests",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "File System", package: "file-system"),
                .target(name: "Rule"),
                .product(name: "Text", package: "text"),
                .target(name: "Rule Rename"),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
            ]
        ),
        .target(
            name: "Rule Fork",
            dependencies: [
                .product(name: "Process", package: "process"),
                .product(name: "Compiler", package: "compiler"),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph"),
                .target(name: "Rule Composition"),
                .target(name: "Rule"),
                .target(name: "Rule Sweep"),
                .product(name: "JSON", package: "json"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "Rule Fork Tests",
            dependencies: [
                .product(name: "Process", package: "process"),
                .product(name: "Compiler", package: "compiler"),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph"),
                .target(name: "Rule Fork"),
                .target(name: "Rule"),
                .target(name: "Rule Sweep"),
                .product(name: "JSON", package: "json"),
            ]
        ),
        .target(
            name: "Rule Command",
            dependencies: [
                .target(name: "Rule Readme"),
                .target(name: "Rule Linter Rule Naming"),
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "Lint", package: "lint"),
                .product(name: "GitHub", package: "github"),
                .target(name: "Rule CI Canon"),
                .target(name: "Rule CI Validation"),
                .target(name: "Rule Composition"),
                .target(name: "Rule Conformance"),
                .target(name: "Rule Counted"),
                .target(name: "Rule Coverage"),
                .target(name: "Rule Fork"),
                .target(name: "Rule Usage"),
                .product(name: "Compiler", package: "compiler"),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph"),
                .target(name: "Rule GitHub"),
                .target(name: "Rule"),
                .target(name: "Rule Rename"),
                .target(name: "Rule Repository Policy"),
                .target(name: "Rule Shader"),
                .target(name: "Rule Source"),
                .target(name: "Rule Source Policy"),
                .target(name: "Rule Source Workspace"),
                .target(name: "Rule Sweep"),
                .target(name: "Source Measurement"),
                .target(name: "Source Report"),
                .product(name: "Async Fanout", package: "async"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Command", package: "command"),
                .product(name: "Console", package: "console"),
                .product(name: "Environment", package: "environment"),
                .product(name: "FIPS 180-4", package: "nist-fips-180-4"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "JSON", package: "json"),
                .product(name: "Kernel", package: "kernel"),
                .product(name: "Object Code", package: "object-code"),
                .product(name: "Package Manager", package: "package-manager"),
                .product(name: "Process", package: "process"),
                .product(name: "Thread", package: "thread"),
            ]
        ),
        .executableTarget(
            name: "Rule CLI",
            dependencies: [
                .target(name: "Rule Command"),
                .target(name: "Rule"),
                .target(name: "Rule Repository Policy"),
                .target(name: "Rule Source"),
                .target(name: "Rule Linter Catalog"),
                .target(name: "Linter Rule Rules"),
                .target(name: "Linter Primitives Rules"),
                .target(name: "Linter Product Rules"),
                .target(name: "Linter Standards Rules"),
                .product(name: "Command", package: "command"),
                .product(name: "Console", package: "console"),
                .product(name: "Environment", package: "environment"),
                .product(name: "GitHub", package: "github"),
                .product(name: "Linter", package: "linter"),
                .product(name: "Process", package: "process"),
            ]
        ),
        .testTarget(
            name: "Rule Command Tests",
            dependencies: [
                .product(name: "Git", package: "git"),
                .product(name: "GitHub", package: "github"),
                .product(name: "FIPS 180-4", package: "nist-fips-180-4"),
                .product(name: "ISO 8601", package: "iso-8601"),
                .product(name: "File System", package: "file-system"),
                .target(name: "Rule CI Canon"),
                .target(name: "Rule CI Validation"),
                .target(name: "Rule Command"),
                .target(name: "Rule Counted"),
                .target(name: "Rule"),
                .target(name: "Rule Repository Policy"),
                .target(name: "Rule Source Policy"),
                .target(name: "Source Report"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Command", package: "command"),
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
        name: "Rule Linter Rule Architecture",
        dependencies: [
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Package", package: "package"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Naming",
        dependencies: [
            .product(name: "Byte", package: "byte"),
            .product(name: "Package", package: "package"),
            .product(name: "File System", package: "file-system"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Foundation",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Framework",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Byte",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Closure",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Idiom",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Manifest",
        dependencies: [
            .target(name: "Rule"),
            .target(name: "Rule Repository Policy"),
            .product(name: "File System", package: "file-system"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "Package", package: "package"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
            .product(name: "Package Manager Model", package: "package-manager"),
            .product(name: "Byte", package: "byte"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Memory",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Concurrency",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Allocation",
        dependencies: [
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Platform",
        dependencies: [
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Structure",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Linter Rule Structure", package: "linter-rule"),
            .product(name: "Byte", package: "byte"),
            .product(name: "Cardinal", package: "cardinal"),
            .product(name: "File System", package: "file-system"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Testing",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Throws",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Try",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Unchecked",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Raw Value",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Cardinal",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
            .product(name: "SwiftOperators", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Linter Rule Rules",
        dependencies: [
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Rule Linter Rule Architecture"),
            .target(name: "Rule Linter Rule Naming"),
            .target(name: "Rule Linter Rule Foundation"),
            .target(name: "Rule Linter Rule Framework"),
            .target(name: "Rule Linter Rule Byte"),
            .target(name: "Rule Linter Rule Closure"),
            .target(name: "Rule Linter Rule Idiom"),
            .target(name: "Rule Linter Rule Manifest"),
            .target(name: "Rule Linter Rule Memory"),
            .target(name: "Rule Linter Rule Concurrency"),
            .target(name: "Rule Linter Rule Allocation"),
            .target(name: "Rule Linter Rule Platform"),
            .target(name: "Rule Linter Rule Structure"),
            .target(name: "Rule Linter Rule Testing"),
            .target(name: "Rule Linter Rule Throws"),
            .target(name: "Rule Linter Rule Try"),
            .target(name: "Rule Linter Rule Unchecked"),
            .target(name: "Rule Linter Rule Raw Value"),
            .target(name: "Rule Linter Rule Cardinal"),
            .product(name: "Linter Rule", package: "linter-rule"),
            .product(name: "Package", package: "package"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Architecture Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Architecture"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "Package", package: "package"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Naming Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Naming"),
            .product(name: "Linter", package: "linter"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "Package", package: "package"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "Text", package: "text"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Foundation Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Foundation"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Framework Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Framework"),
            .product(name: "Linter Rule Testing", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Byte Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Byte"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Closure Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Closure"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Idiom Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Idiom"),
            .product(name: "Linter", package: "linter"),
            .product(name: "Linter Rule Testing", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "Text", package: "text"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Manifest Tests",
        dependencies: [
            .product(name: "GitHub", package: "github"),
            .target(name: "Rule"),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Memory Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Memory"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Concurrency Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Concurrency"),
            .product(name: "Linter", package: "linter"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
            .product(name: "Text", package: "text"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Platform Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Platform"),
            .product(name: "Linter Rule Testing", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Allocation Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Allocation"),
            .target(name: "Rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Structure Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Structure"),
            .product(name: "Linter Rule Structure", package: "linter-rule"),
            .product(name: "Linter Rule Testing", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Testing Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Testing"),
            .product(name: "Linter Rule Testing", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "Text", package: "text"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Throws Tests",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter", package: "linter"),
            .target(name: "Rule Linter Rule Throws"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Try Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Try"),
            .product(name: "Linter", package: "linter"),
            .product(name: "Byte", package: "byte"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Unchecked Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Unchecked"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Raw Value Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Raw Value"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Cardinal Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Cardinal"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Linter Rule Rules Tests",
        dependencies: [
            .target(name: "Linter Rule Rules"),
            .target(name: "Rule"),
            .product(name: "Linter Rule", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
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
        name: "Rule Linter Rule Seam",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Seam Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Seam"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Adapter",
        dependencies: [
            .target(name: "Rule Linter Rule Seam"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Adapter Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Adapter"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule SQL",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule SQL Tests",
        dependencies: [
            .target(name: "Rule Linter Rule SQL"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule View",
        dependencies: [
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule View Tests",
        dependencies: [
            .target(name: "Rule Linter Rule View"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Feature",
        dependencies: [
            .target(name: "Rule Linter Rule Seam"),
            .target(name: "Rule Linter Rule View"),
            .product(name: "File System", package: "file-system"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Feature Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Feature"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Rule Linter Rule Product",
        dependencies: [
            .product(name: "File System", package: "file-system"),
            .target(name: "Rule Linter Rule Adapter"),
            .target(name: "Rule Linter Rule Manifest"),
            .target(name: "Rule Linter Rule Seam"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Scope", package: "linter-rule"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Product Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Product"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
        ]
    ),
    .target(
        name: "Linter Product Rules",
        dependencies: [
            .target(name: "Rule Linter Rule Adapter"),
            .target(name: "Rule Linter Rule Feature"),
            .target(name: "Rule Linter Rule Naming"),
            .target(name: "Rule Linter Rule Product"),
            .target(name: "Rule Linter Rule Seam"),
            .target(name: "Rule Linter Rule SQL"),
            .target(name: "Rule Linter Rule View"),
            .target(name: "Linter Rule Rules"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule", package: "linter-rule"),
        ]
    ),
    .testTarget(
        name: "Linter Product Rules Tests",
        dependencies: [
            .target(name: "Linter Product Rules"),
            .target(name: "Linter Rule Rules"),
            .product(name: "Lint", package: "lint"),
            .product(name: "Linter Rule", package: "linter-rule"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Linter Primitives Rules",
        dependencies: [
            .target(name: "Rule Linter Rule Naming"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Primitives Linter Rule Tower"),
            .target(name: "Linter Rule Rules"),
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
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "SwiftParser", package: "swift-syntax"),
        ]
    ),
    .target(
        name: "Linter Standards Rules",
        dependencies: [
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Linter Rule Rules"),
            .target(name: "Rule Linter Rule Naming"),
            .target(name: "Rule Linter Rule Raw Value"),
            .target(name: "Rule Linter Rule Structure"),
        ]
    ),
    .testTarget(
        name: "Linter Standards Rules Tests",
        dependencies: [
            .target(name: "Linter Standards Rules"),
            .product(name: "Linter Rule Test Support", package: "linter-rule"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Linter Rule Rules"),
            .target(name: "Rule Linter Rule Manifest"),
            .target(name: "Rule Linter Rule Naming"),
            .target(name: "Rule Linter Rule Raw Value"),
            .target(name: "Rule Linter Rule Structure"),
            .target(name: "Rule Linter Rule Testing"),
        ]
    ),
    .target(
        name: "Rule Linter Catalog",
        dependencies: [
            .target(name: "Rule"),
            .product(name: "Byte", package: "byte"),
            .product(name: "Lint", package: "lint"),
            .product(name: "SwiftParser", package: "swift-syntax"),
            .product(name: "SwiftSyntax", package: "swift-syntax"),
        ]
    ),
    .testTarget(
        name: "Rule Linter Catalog Tests",
        dependencies: [
            .product(name: "GitHub", package: "github"),
            .target(name: "Rule Linter Catalog"),
            .target(name: "Rule Linter Rule Naming"),
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint"),
            .target(name: "Linter Rule Rules"),
            .target(name: "Linter Primitives Rules"),
            .target(name: "Linter Standards Rules"),
        ]
    ),
]
package.targets += linterRuleTargets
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
