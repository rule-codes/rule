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
            name: "Rule Definitions",
            targets: ["Rule Definitions"]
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
            name: "Rule Checkout",
            targets: ["Rule Checkout"]
        ),
        .library(
            name: "Rule Manifest",
            targets: ["Rule Manifest"]
        ),
        .library(
            name: "Rule Repository Policy",
            targets: ["Rule Repository Policy"]
        ),
    ],
    traits: [
        .trait(
            name: "Command",
            description: "The rule command, the linter's rules and all else beside the products Rule, Rule Checkout and Rule Manifest.",
            enabledTraits: ["Manifest"]
        ),
        .trait(
            name: "Manifest",
            description: "Rule Manifest: the reader of what a package's manifest says about a checkout."
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/ascii", branch: "main"),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/lexer", branch: "main"),
        .package(url: "https://github.com/rule-codes/yaml", branch: "main"),
        .package(url: "https://github.com/rule-codes/text", branch: "main", traits: ["Byte"]),
        .package(url: "https://github.com/rule-codes/tagged", branch: "main"),
        .package(url: "https://github.com/rule-codes/shader-compiler", branch: "main"),
        .package(url: "https://github.com/rule-codes/linter", branch: "main"),
        .package(url: "https://github.com/rule-codes/compiler", branch: "main"),
        .package(url: "https://github.com/rule-codes/compiler-symbol-graph", branch: "main"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
        .package(
            url: "https://github.com/rule-codes/standard-library-extensions",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/async", branch: "main"),
        .package(url: "https://github.com/rule-codes/either", branch: "main"),
        .package(url: "https://github.com/rule-codes/diagnostic", branch: "main"),
        .package(url: "https://github.com/rule-codes/lint", branch: "main", traits: ["Rule"]),
        .package(url: "https://github.com/rule-codes/source", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-8601-1", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-4217", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4648", branch: "main"),
        .package(url: "https://github.com/rule-codes/nist-fips-180", branch: "main"),
        .package(url: "https://github.com/rule-codes/dwarf", branch: "main"),
        .package(url: "https://github.com/rule-codes/object-code", branch: "main"),
        .package(url: "https://github.com/rule-codes/w3c-webassembly", branch: "main"),
        .package(url: "https://github.com/rule-codes/command", branch: "main"),
        .package(url: "https://github.com/rule-codes/console", branch: "main"),
        .package(url: "https://github.com/rule-codes/environment", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main", traits: ["Threads"]),
        .package(url: "https://github.com/rule-codes/git", branch: "main", traits: ["JSON"]),
        .package(url: "https://github.com/rule-codes/json", branch: "main", traits: ["Macros", "Version"]),
        .package(url: "https://github.com/rule-codes/kernel", branch: "main"),
        .package(url: "https://github.com/rule-codes/package-manager", branch: "main"),
        .package(url: "https://github.com/rule-codes/package", branch: "main"),
        .package(url: "https://github.com/rule-codes/package-graph", branch: "main", traits: ["SwiftSyntax"]),
        .package(url: "https://github.com/rule-codes/path", branch: "main"),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/process", branch: "main"),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
        .package(url: "https://github.com/rule-codes/sweep", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
        .package(url: "https://github.com/rule-codes/version", branch: "main", traits: ["Parser"]),
        .package(url: "https://github.com/rule-codes/guidance", branch: "main"),
        .package(url: "https://github.com/rule-codes/markdown", branch: "main"),
        .package(url: "https://github.com/rule-codes/plist", branch: "main"),
    ],
    targets: [
        .target(
            name: "Source Measurement",
            dependencies: [
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .product(name: "JSON Version", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git JSON", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "Source", package: "source", condition: .when(traits: ["Command"])),
                .product(name: "Diagnostic", package: "diagnostic", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "JSON Macros", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Profile",
            dependencies: [
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .product(name: "JSON Version", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Source Measurement"),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "JSON Macros", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Swift Format",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source SwiftLint",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Linter",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Execution",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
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
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git JSON", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "JSON Macros", package: "json", condition: .when(traits: ["Command"])),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Source Repair",
            dependencies: [
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .target(name: "Source Report"),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ],
            swiftSettings: vendoredSourceSettings
        ),
        .target(
            name: "Rule",
            dependencies: [
                .product(name: "Product Macro", package: "product"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Async Fanout", package: "async"),
                .product(name: "JSON", package: "json"),
                .product(name: "Kernel System", package: "kernel"),
            ]
        ),
        .target(
            name: "Rule Checkout",
            dependencies: [
                .product(name: "Git", package: "git"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Manifest",
            dependencies: [
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .product(name: "Path", package: "path"),
                .target(name: "Rule"),
                .target(name: "Rule Checkout"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "Rule Manifest Tests",
            dependencies: [
                .product(name: "File System", package: "file-system"),
                .product(name: "Git", package: "git"),
                .target(name: "Rule"),
                .target(name: "Rule Checkout"),
                .target(name: "Rule Manifest"),
            ],
            exclude: ["Fixtures"]
        ),
        .testTarget(
            name: "Rule Checkout Tests",
            dependencies: [
                .product(name: "Git", package: "git"),
                .target(name: "Rule"),
                .target(name: "Rule Checkout"),
            ]
        ),
        .target(
            name: "Rule Source Workspace",
            dependencies: [
                .target(name: "Rule"),
                .target(name: "Rule Manifest"),
                .target(name: "Rule Source Policy"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git Client", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Source Measurement"),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Source Policy",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .target(name: "Source Profile"),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Compare",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Compare Tests",
            dependencies: [
                .target(name: "Rule Compare"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule CI Canon",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "ASCII", package: "ascii", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule CI Workflow",
            dependencies: [
                .product(name: "Lexer", package: "lexer", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .product(name: "YAML", package: "yaml", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule CI Validation",
            dependencies: [
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule CI Workflow"),
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "Environment", package: "environment", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Process", package: "process", condition: .when(traits: ["Command"])),
                .product(
                    name: "Standard Library Extensions",
                    package: "standard-library-extensions",
                    condition: .when(traits: ["Command"])
                ),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Repository Policy",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Source Profile",
            dependencies: [
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
                .target(name: "Linter Product Rules"),
                .target(name: "Linter Rule Rules"),
                .target(name: "Rule"),
                .target(name: "Rule Source Policy"),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
            ]
        ),
        .target(
            name: "Rule Source",
            dependencies: [
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .product(name: "JSON Version", package: "json", condition: .when(traits: ["Command"])),
                .target(name: "Rule Counted"),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Environment", package: "environment", condition: .when(traits: ["Command"])),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .target(name: "Rule Source Policy"),
                .target(name: "Rule Source Profile"),
                .target(name: "Rule Source Workspace"),
                .product(name: "Async Fanout", package: "async", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "Process", package: "process", condition: .when(traits: ["Command"])),
                .target(name: "Source Execution"),
                .target(name: "Source Measurement"),
                .target(name: "Source Profile"),
                .target(name: "Source Repair"),
                .target(name: "Source Linter"),
                .target(name: "Source Report"),
                .target(name: "Source Swift Format"),
                .target(name: "Source SwiftLint"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Thread", package: "thread", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Tests",
            dependencies: [
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .target(name: "Rule Source"),
                .target(name: "Rule Source Policy"),
                .target(name: "Rule Source Profile"),
                .target(name: "Rule Source Workspace"),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git Client", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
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
            dependencies: [
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Command"])), .target(name: "Rule"), .target(name: "Rule CI Canon"), .target(name: "Rule Repository Policy"),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule CI Workflow Tests",
            dependencies: [
                .target(name: "Rule"),
                .target(name: "Rule CI Workflow"),
            ]
        ),
        .testTarget(
            name: "Rule Repository Policy Tests",
            dependencies: [
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule Repository Policy"),
                .target(name: "Rule"),
                .product(name: "Package Manager", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Source Policy Tests",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .target(name: "Rule Source Policy"),
                .target(name: "Rule"),
                .target(name: "Source Profile"),
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule CI Validation Tests",
            dependencies: [
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule CI Validation"),
                .target(name: "Rule"),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Process", package: "process", condition: .when(traits: ["Command"])),
            ],
            exclude: ["Fixtures"]
        ),
        .target(
            name: "Rule Shader",
            dependencies: [
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git Client", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Process", package: "process", condition: .when(traits: ["Command"])),
                .product(name: "Shader Compiler", package: "shader-compiler", condition: .when(traits: ["Command"])),
                .product(name: "W3C WebAssembly", package: "w3c-webassembly", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Composition",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git JSON", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "JSON Macros", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Composition Tests",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Async Fanout", package: "async", condition: .when(traits: ["Command"])),
                .target(name: "Rule Composition"),
                .target(name: "Rule"),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Sweep",
            dependencies: [
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .target(name: "Rule Composition"),
                .target(name: "Rule"),
                .target(name: "Rule Counted"),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git Client", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions", condition: .when(traits: ["Command"])),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .product(name: "Sweep", package: "sweep", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Sweep Tests",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .target(name: "Rule Composition"),
                .target(name: "Rule"),
                .target(name: "Rule Sweep"),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git Client", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Time", package: "time", condition: .when(traits: ["Command"])),
                .product(name: "Sweep", package: "sweep", condition: .when(traits: ["Command"])),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Counted",
            dependencies: [
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Counted Tests",
            dependencies: [
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule Counted"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Conformance",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .target(name: "Rule Counted"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Conformance Tests",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Conformance"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Reason",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Reason Tests",
            dependencies: [
                .target(name: "Rule Reason"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Waiver",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .target(name: "Rule Reason"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Waiver Tests",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Waiver"),
                .target(name: "Rule"),
                .target(name: "Rule Reason"),
            ]
        ),
        .target(
            name: "Rule Coverage",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Coverage Tests",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule Coverage"),
                .target(name: "Rule"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Trap",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
                .product(name: "Source", package: "source", condition: .when(traits: ["Command"])),
                .product(name: "Diagnostic", package: "diagnostic", condition: .when(traits: ["Command"])),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .target(name: "Rule Reason"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Trap Tests",
            dependencies: [
                .product(name: "Process", package: "process", condition: .when(traits: ["Command"])),
                .target(name: "Rule Trap"),
                .target(name: "Rule"),
                .target(name: "Rule Reason"),
            ]
        ),
        .target(
            name: "Rule Break",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .target(name: "Rule Coverage"),
                .target(name: "Rule Reason"),
                .product(name: "SwiftOperators", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Break Tests",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule Break"),
                .target(name: "Rule Coverage"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Laws",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule Counted"),
                .target(name: "Rule Coverage"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Laws Tests",
            dependencies: [
                .target(name: "Rule Laws"),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .target(name: "Rule Coverage"),
            ]
        ),
        .target(
            name: "Rule Readme",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .product(name: "ISO 4217", package: "iso-4217", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "Markdown", package: "markdown", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .target(name: "Rule Laws"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Readme Tests",
            dependencies: [
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule Laws"),
                .product(name: "ISO 4217", package: "iso-4217", condition: .when(traits: ["Command"])),
                .target(name: "Rule Readme"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Index",
            dependencies: [
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Index Tests",
            dependencies: [
                .target(name: "Rule Index"),
                .target(name: "Rule"),
            ]
        ),
        .target(
            name: "Rule Required",
            dependencies: [
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .target(name: "Rule Index"),
                .product(name: "Compiler", package: "compiler", condition: .when(traits: ["Command"])),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph", condition: .when(traits: ["Command"])),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Limits",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Limits Tests",
            dependencies: [
                .target(name: "Rule Limits"),
                .target(name: "Rule"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Required Tests",
            dependencies: [
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .target(name: "Rule Required"),
                .target(name: "Rule"),
                .target(name: "Rule Index"),
                .product(name: "Compiler", package: "compiler", condition: .when(traits: ["Command"])),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph", condition: .when(traits: ["Command"])),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Usage",
            dependencies: [
                .target(name: "Rule"),
                .product(name: "Compiler", package: "compiler", condition: .when(traits: ["Command"])),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Usage Tests",
            dependencies: [
                .target(name: "Rule Usage"),
                .target(name: "Rule"),
                .product(name: "Compiler", package: "compiler", condition: .when(traits: ["Command"])),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Rename",
            dependencies: [
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Command"])),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Rename Tests",
            dependencies: [
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .target(name: "Rule"),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .target(name: "Rule Rename"),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Fork",
            dependencies: [
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Compiler", package: "compiler", condition: .when(traits: ["Command"])),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph", condition: .when(traits: ["Command"])),
                .target(name: "Rule Composition"),
                .target(name: "Rule"),
                .target(name: "Rule Sweep"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
                .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Fork Tests",
            dependencies: [
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Compiler", package: "compiler", condition: .when(traits: ["Command"])),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph", condition: .when(traits: ["Command"])),
                .target(name: "Rule Fork"),
                .target(name: "Rule"),
                .target(name: "Rule Sweep"),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
            ]
        ),
        .target(
            name: "Rule Command",
            dependencies: [
                .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
                .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
                .product(name: "Plist", package: "plist", condition: .when(traits: ["Command"])),
                .product(name: "Either", package: "either", condition: .when(traits: ["Command"])),
                .product(name: "Diagnostic", package: "diagnostic", condition: .when(traits: ["Command"])),
                .target(name: "Rule Readme"),
                .target(name: "Rule Break"),
                .target(name: "Rule Trap"),
                .target(name: "Rule Reason"),
                .target(name: "Rule Checkout"),
                .target(name: "Rule Manifest"),
                .target(name: "Rule Compare"),
                .product(name: "Guidance", package: "guidance", condition: .when(traits: ["Command"])),
                .target(name: "Rule Linter Rule Naming"),
                .target(name: "Rule Linter Rule Manifest"),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .target(name: "Rule CI Canon"),
                .target(name: "Rule CI Validation"),
                .target(name: "Rule Composition"),
                .target(name: "Rule Conformance"),
                .target(name: "Rule Counted"),
                .target(name: "Rule Coverage"),
                .target(name: "Rule Fork"),
                .target(name: "Rule Laws"),
                .target(name: "Rule Index"),
                .target(name: "Rule Limits"),
                .target(name: "Rule Required"),
                .target(name: "Rule Usage"),
                .target(name: "Rule Waiver"),
                .product(name: "Compiler", package: "compiler", condition: .when(traits: ["Command"])),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph", condition: .when(traits: ["Command"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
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
                .product(name: "Async Fanout", package: "async", condition: .when(traits: ["Command"])),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .product(name: "Command", package: "command", condition: .when(traits: ["Command"])),
                .product(name: "Console", package: "console", condition: .when(traits: ["Command"])),
                .product(name: "DWARF", package: "dwarf", condition: .when(traits: ["Command"])),
                .product(name: "Environment", package: "environment", condition: .when(traits: ["Command"])),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git Client", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "IETF RFC 4648", package: "ietf-rfc-4648", condition: .when(traits: ["Command"])),
                .product(name: "ISO 8601-1", package: "iso-8601-1", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Kernel", package: "kernel", condition: .when(traits: ["Command"])),
                .product(name: "Object Code", package: "object-code", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Process", package: "process", condition: .when(traits: ["Command"])),
                .product(name: "Process Current", package: "process", condition: .when(traits: ["Command"])),
                .product(name: "Thread", package: "thread", condition: .when(traits: ["Command"])),
                .product(name: "Time", package: "time", condition: .when(traits: ["Command"])),
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
                .product(name: "Sweep", package: "sweep", condition: .when(traits: ["Command"])),
            ],
            plugins: [.plugin(name: "Rule Commit")]
        ),
        .executableTarget(
            name: "Rule Commit Writer",
            dependencies: [
                .product(name: "Byte", package: "byte"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Process", package: "process"),
                .product(name: "Process Current", package: "process"),
            ]
        ),
        .plugin(
            name: "Rule Commit",
            capability: .buildTool(),
            dependencies: [.target(name: "Rule Commit Writer")],
            path: "Sources/Rule Commit"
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
                .target(name: "Linter Product Rules"),
                .product(name: "Command", package: "command", condition: .when(traits: ["Command"])),
                .product(name: "Console", package: "console", condition: .when(traits: ["Command"])),
                .product(name: "Environment", package: "environment", condition: .when(traits: ["Command"])),
                .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
                .product(name: "Process", package: "process", condition: .when(traits: ["Command"])),
                .product(name: "Process Current", package: "process", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Rule Command Tests",
            dependencies: [
                .product(name: "Tagged", package: "tagged", condition: .when(traits: ["Command"])),
                .target(name: "Rule Fork"),
                .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
                .target(name: "Rule Readme"),
                .product(name: "Object Code", package: "object-code", condition: .when(traits: ["Command"])),
                .target(name: "Rule Sweep"),
                .target(name: "Rule Break"),
                .product(name: "Kernel", package: "kernel", condition: .when(traits: ["Command"])),
                .target(name: "Rule Checkout"),
                .target(name: "Rule Compare"),
                .target(name: "Rule Coverage"),
                .target(name: "Rule Reason"),
                .product(name: "Guidance", package: "guidance", condition: .when(traits: ["Command"])),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
                .target(name: "Rule Source"),
                .target(name: "Rule Linter Rule Manifest"),
                .target(name: "Rule Composition"),
                .target(name: "Rule Index"),
                .target(name: "Rule Limits"),
                .target(name: "Rule Required"),
                .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "Git Client", package: "git", condition: .when(traits: ["Command"])),
                .product(name: "DWARF", package: "dwarf", condition: .when(traits: ["Command"])),
                .product(name: "NIST FIPS 180", package: "nist-fips-180", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .target(name: "Rule CI Canon"),
                .target(name: "Rule CI Validation"),
                .target(name: "Linter Rule Rules"),
                .target(name: "Rule Command"),
                .target(name: "Rule Counted"),
                .target(name: "Rule"),
                .target(name: "Rule Repository Policy"),
                .target(name: "Rule Source Policy"),
                .target(name: "Source Report"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
                .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Lint Rule", package: "lint", condition: .when(traits: ["Command"])),
                .product(name: "Command", package: "command", condition: .when(traits: ["Command"])),
                .product(name: "JSON", package: "json", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
                .product(name: "Process", package: "process", condition: .when(traits: ["Command"])),
                .product(name: "Thread", package: "thread", condition: .when(traits: ["Command"])),
                .product(name: "Compiler", package: "compiler", condition: .when(traits: ["Command"])),
                .product(name: "Compiler Symbol Graph", package: "compiler-symbol-graph", condition: .when(traits: ["Command"])),
                .product(name: "Sweep", package: "sweep", condition: .when(traits: ["Command"])),
                .product(name: "Version", package: "version", condition: .when(traits: ["Command"])),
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
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule Linter Rule Adapter"),
            .target(name: "Rule"),
            .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Naming",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
            .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
            .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Foundation",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule Linter Rule Adapter"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Framework",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Byte",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Closure",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Idiom",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Manifest",
        dependencies: [
            .target(name: "Rule Manifest"),
            .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Package", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule"),
            .target(name: "Rule Repository Policy"),
            .product(name: "Console", package: "console", condition: .when(traits: ["Command"])),
            .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Package Manager Model", package: "package-manager", condition: .when(traits: ["Command"])),
            .product(name: "Package Graph Syntax", package: "package-graph", condition: .when(traits: ["Command"])),
            .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
            .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Memory",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Concurrency",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Allocation",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Platform",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Manifest"),
            .target(name: "Rule Linter Rule Naming"),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Structure",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Lint Rule Structure", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
            .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["Command"])),
            .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Testing",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Throws",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Try",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Unchecked",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Raw Value",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Cardinal",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftOperators", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Linter Rule Rules",
        dependencies: [
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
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
            .target(name: "Rule Linter Rule Product"),
            .target(name: "Rule Linter Rule Seam"),
            .target(name: "Rule Linter Rule Structure"),
            .target(name: "Rule Linter Rule Testing"),
            .target(name: "Rule Linter Rule Throws"),
            .target(name: "Rule Linter Rule Try"),
            .target(name: "Rule Linter Rule Unchecked"),
            .target(name: "Rule Linter Rule Raw Value"),
            .target(name: "Rule Linter Rule Cardinal"),
            .product(name: "Lint Rule", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Architecture Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Architecture"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Naming Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Naming"),
            .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Package", package: "package", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Foundation Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Foundation"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Framework Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Framework"),
            .product(name: "Lint Rule Testing", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Byte Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Byte"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Closure Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Closure"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Idiom Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Idiom"),
            .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Manifest Tests",
        dependencies: [
            .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Package", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule"),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Memory Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Memory"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Concurrency Tests",
        dependencies: [
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Concurrency"),
            .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Platform Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Platform"),
            .product(name: "Lint Rule Testing", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Allocation Tests",
        dependencies: [
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Allocation"),
            .target(name: "Rule"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Structure Tests",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Structure"),
            .product(name: "Lint Rule Structure", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Testing", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Testing Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Testing"),
            .product(name: "Lint Rule Testing", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Throws Tests",
        dependencies: [
            .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Throws"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Try Tests",
        dependencies: [
            .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Try"),
            .product(name: "Linter", package: "linter", condition: .when(traits: ["Command"])),
            .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Unchecked Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Unchecked"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Raw Value Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Raw Value"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Cardinal Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Cardinal"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Linter Rule Rules Tests",
        dependencies: [
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Linter Rule Rules"),
            .target(name: "Rule"),
            .target(name: "Rule Linter Rule Architecture"),
            .target(name: "Rule Linter Rule Manifest"),
            .target(name: "Rule Linter Rule Naming"),
            .target(name: "Rule Linter Rule Raw Value"),
            .target(name: "Rule Linter Rule Structure"),
            .target(name: "Rule Linter Rule Testing"),
            .product(name: "Lint Rule", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Seam",
        dependencies: [
            .product(name: "Git", package: "git", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Seam Tests",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Seam"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Adapter",
        dependencies: [
            .target(name: "Rule Definitions"),
            .target(name: "Rule Linter Rule Seam"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Adapter Tests",
        dependencies: [
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Adapter"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Definitions",
        dependencies: [
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule"),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Definitions", package: "lint", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule SQL",
        dependencies: [
            .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule SQL Tests",
        dependencies: [
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule Linter Rule SQL"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule View",
        dependencies: [
            .target(name: "Rule Definitions"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule View Tests",
        dependencies: [
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule View"),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Feature",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule Linter Rule Seam"),
            .target(name: "Rule Linter Rule View"),
            .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Feature Tests",
        dependencies: [
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Feature"),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Rule Product",
        dependencies: [
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Adapter"),
            .target(name: "Rule Linter Rule Manifest"),
            .target(name: "Rule Linter Rule Seam"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Scope", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Rule Product Tests",
        dependencies: [
            .target(name: "Rule Linter Rule Manifest"),
            .product(name: "Text", package: "text", condition: .when(traits: ["Command"])),
            .target(name: "Rule Linter Rule Product"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule", package: "lint", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Linter Product Rules",
        dependencies: [
            .target(name: "Rule Linter Rule Manifest"),
            .target(name: "Rule Linter Rule Architecture"),
            .target(name: "Rule Linter Rule Adapter"),
            .target(name: "Rule Linter Rule Feature"),
            .target(name: "Rule Linter Rule Naming"),
            .target(name: "Rule Linter Rule Product"),
            .target(name: "Rule Linter Rule Seam"),
            .target(name: "Rule Linter Rule SQL"),
            .target(name: "Rule Linter Rule View"),
            .target(name: "Linter Rule Rules"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Linter Product Rules Tests",
        dependencies: [
            .product(name: "Lint Rule Structure", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule Linter Rule Closure"),
            .target(name: "Rule Linter Rule Framework"),
            .target(name: "Rule Linter Rule Structure"),
            .target(name: "Rule Linter Rule Testing"),
            .target(name: "Rule Linter Rule Throws"),
            .target(name: "Linter Product Rules"),
            .target(name: "Linter Rule Rules"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Rule Test Support", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .target(
        name: "Rule Linter Catalog",
        dependencies: [
            .product(name: "Product Macro", package: "product", condition: .when(traits: ["Command"])),
            .target(name: "Rule Definitions"),
            .target(name: "Rule"),
            .product(name: "Byte", package: "byte", condition: .when(traits: ["Command"])),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Path", package: "path", condition: .when(traits: ["Command"])),
            .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Command"])),
            .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Command"])),
        ]
    ),
    .testTarget(
        name: "Rule Linter Catalog Tests",
        dependencies: [
            .target(name: "Rule Linter Catalog"),
            .target(name: "Rule Linter Rule Architecture"),
            .target(name: "Rule Linter Rule Manifest"),
            .target(name: "Rule Linter Rule Naming"),
            .target(name: "Rule Linter Rule SQL"),
            .target(name: "Rule"),
            .product(name: "Lint", package: "lint", condition: .when(traits: ["Command"])),
            .product(name: "Lint Place", package: "lint", condition: .when(traits: ["Command"])),
            .target(name: "Linter Rule Rules"),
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
