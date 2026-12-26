#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `manifest naming grammar Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`manifest naming grammar Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "Package.swift"
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`manifest naming grammar`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`manifest naming grammar Tests`.Unit {
        @Test
        func `concatenated target name is flagged`() {
            let source = """
                let package = Package(
                  name: "rule-application",
                  targets: [
                    .executableTarget(name: "RuleArchitectureCLI")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "manifest naming grammar")
            #expect(findings.first?.message.contains("RuleArchitectureCLI") == true)
        }

        @Test
        func `concatenated product name is flagged`() {
            let source = """
                let package = Package(
                  name: "rule-application",
                  products: [
                    .library(name: "RuleApplication", targets: ["Rule Application"])
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `non kebab package name is flagged`() {
            for bad in ["SwiftRule", "rule_application", "Rule-Application"] {
                let source = """
                    let package = Package(name: "\(bad)")
                    """
                let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
                #expect(findings.count == 1, "expected slug finding for '\(bad)'")
            }
        }

        @Test
        func `concatenated path segment under a spaced target is flagged`() {
            let source = """
                let package = Package(
                  name: "rule-application",
                  targets: [
                    .target(name: "Rule Application", path: "Sources/RuleApplication")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(
                findings.first?.message.contains("differs from the target name only by spacing") == true
            )
        }

        @Test
        func `spaced names and kebab slug are permitted`() {
            let source = """
                let package = Package(
                  name: "rule-codes-linter-rules",
                  products: [
                    .library(name: "Rule Linter Rule Naming", targets: ["Rule Linter Rule Naming"]),
                    .executable(name: "Rule Architecture CLI", targets: ["Rule Architecture CLI"]),
                  ],
                  targets: [
                    .target(name: "Rule Linter Rule Naming"),
                    .testTarget(
                      name: "Rule Linter Rule Naming Tests",
                      path: "Tests/Rule Linter Rule Naming Tests"
                    ),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single word lowercase executable name is permitted`() {
            let source = """
                let package = Package(
                  name: "rule",
                  targets: [
                    .executableTarget(name: "rule")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`manifest naming grammar Tests`.`Edge Case` {
        @Test
        func `third party dependency names are not policed`() {
            let source = """
                let package = Package(
                  name: "swift-example",
                  dependencies: [
                    .package(url: "https://github.com/apple/swift-collections.git", branch: "main")
                  ],
                  targets: [
                    .target(
                      name: "Example",
                      dependencies: [
                        .product(name: "OrderedCollections", package: "swift-collections")
                      ]
                    )
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `substantive path difference is silent residue`() {
            let source = """
                let package = Package(
                  name: "swift-memory",
                  targets: [
                    .target(name: "Memory Test Support", path: "Tests/Support")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `brand token words are exempt`() {
            let source = """
                let package = Package(
                  name: "swift-github-standard",
                  targets: [
                    .target(name: "GitHub Standard")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `the OpenID Foundation's spelling is a brand token`() {
            let source = """
                let package = Package(
                  name: "openid-connect",
                  products: [.library(name: "OpenID Connect", targets: ["OpenID Connect"])],
                  targets: [
                    .target(name: "OpenID Connect")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested test manifest package name testing is permitted`() {
            let source = """
                let package = Package(name: "testing")
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non manifest file is out of surface`() {
            let source = """
                let package = Package(name: "NotAManifest", targets: [.target(name: "FooBar")])
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(
                in: source,
                file: "Sources/App/Builder.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `versioned manifest variant is in surface`() {
            let source = """
                let package = Package(name: "Bad_Name")
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(
                in: source,
                file: "Package@swift-6.2.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `spaced name with one concatenated word still fires`() {
            let source = """
                let package = Package(
                  name: "rule-application",
                  targets: [
                    .target(name: "Rule ArchitectureCLI")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("'ArchitectureCLI'") == true)
        }

        @Test
        func `matching path segment is permitted`() {
            let source = """
                let package = Package(
                  name: "rule-application",
                  targets: [
                    .target(name: "Rule Application", path: "Sources/Rule Application")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `concatenated system library name is flagged`() {
            let source = """
                let package = Package(
                  name: "swift-image-magick",
                  targets: [
                    .systemLibrary(name: "CImageMagickShim", pkgConfig: "MagickWand-7.Q16HDRI")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("CImageMagickShim") == true)
        }

        @Test
        func `spaced system library name is permitted`() {
            let source = """
                let package = Package(
                  name: "swift-image-magick",
                  targets: [
                    .systemLibrary(name: "Image Magick Shims", pkgConfig: "MagickWand-7.Q16HDRI")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single lowercase system library name is silent residue owned by the validator`() {
            let source = """
                let package = Package(
                  name: "swift-image-magick",
                  targets: [
                    .systemLibrary(name: "imagemagick", pkgConfig: "MagickWand-7.Q16HDRI")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `concatenated path segment under a spaced system library is flagged`() {
            let source = """
                let package = Package(
                  name: "swift-image-magick",
                  targets: [
                    .systemLibrary(name: "Image Magick Shims", path: "Sources/ImageMagickShims")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("ImageMagickShims") == true)
        }
    }

    extension `Lint.Rule Tests`.`manifest naming grammar Tests`.`Edge Case` {
        @Test
        func `a framework name is concatenated unless the rule is given it`() {
            let parsed = Lint.Source.parsed(
                from: #"let package = Package(name: "reader", targets: [.target(name: "Reader ZebraKit")])"#,
                file: "Package.swift"
            )
            #expect(!Lint.Rule.`manifest naming grammar`.observe(parsed, .warning).findings.isEmpty)
            #expect(Lint.Rule.`manifest naming grammar`(words: ["ZebraKit"]).observe(parsed, .warning).findings.isEmpty)
        }

        @Test(arguments: ["SQLite Shims", "SQLite Data CloudKit"])
        func `a name whose spelling an authority fixes is one word`(target: Swift::String) {
            let parsed = Lint.Source.parsed(
                from: #"let package = Package(name: "swift-sqlite", targets: [.target(name: "\#(target)")])"#,
                file: "Package.swift"
            )
            #expect(Lint.Rule.`manifest naming grammar`.observe(parsed, .warning).findings.isEmpty, "\(target)")
        }

        @Test
        func `a given word run into another word is still concatenated`() {
            let parsed = Lint.Source.parsed(
                from: #"let package = Package(name: "reader", targets: [.target(name: "ReaderSwiftUI")])"#,
                file: "Package.swift"
            )
            #expect(!Lint.Rule.`manifest naming grammar`(words: ["SwiftUI"]).observe(parsed, .warning).findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`manifest naming grammar Tests`.`Edge Case` {
        @Test
        func `a package named for an address passes only where the dot is a separator`() {
            let parsed = Lint.Source.parsed(from: "let package = Package(name: \"nl.example.org\")", file: "Package.swift")
            #expect(Lint.Rule.`manifest naming grammar`(words: [], separators: ["."]).observe(parsed, .warning).findings.isEmpty)
            #expect(Lint.Rule.`manifest naming grammar`.observe(parsed, .warning).findings.count == 1)
        }

        @Test
        func `an address with an empty label is flagged`() {
            let parsed = Lint.Source.parsed(from: "let package = Package(name: \"example..org\")", file: "Package.swift")
            #expect(Lint.Rule.`manifest naming grammar`(words: [], separators: ["."]).observe(parsed, .warning).findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`manifest naming grammar Tests`.Unit {
        @Test(arguments: [("messagepack", "MessagePack"), ("linkedin", "LinkedIn"), ("onesignal-api", "OneSignal")])
        func `brand tokens name a target and a product`(package: Swift::String, brand: Swift::String) {
            let source = """
                let package = Package(
                  name: "\(package)",
                  products: [
                    .library(name: "\(brand)", targets: ["\(brand)"]),
                    .library(name: "\(brand) HTTP Client", targets: ["\(brand) HTTP Client"]),
                  ],
                  targets: [
                    .target(name: "\(brand)"),
                    .target(name: "\(brand) HTTP Client"),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.isEmpty, "\(brand)")
        }
    }

    extension `Lint.Rule Tests`.`manifest naming grammar Tests`.`Edge Case` {
        @Test(arguments: ["Clock QuartzCore", "Clock Quartz Core", "Picture SwiftUI"])
        func `a platform adapter target name`(name: Swift::String) {
            let source = """
                let package = Package(
                  name: "swift-clock",
                  targets: [
                    .target(name: "\(name)")
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`manifest naming grammar Tests`.findings(in: source)
            #expect(findings.count == (name == "Clock QuartzCore" ? 1 : 0))
        }
    }
#endif
