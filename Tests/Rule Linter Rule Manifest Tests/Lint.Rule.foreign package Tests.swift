#if Command
    import Git
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `foreign package Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`foreign package Tests`.Unit {
        @Test
        func `the owner of a GitHub URL is read in each form`() {
            #expect(manifestForeignPackageOwner("https://github.com/rule-codes/json") == "rule-codes")
            #expect(manifestForeignPackageOwner("https://github.com/Rule-Codes/json.git") == "rule-codes")
            #expect(manifestForeignPackageOwner("git@github.com:openai/openai-swift.git") == "openai")
            #expect(manifestForeignPackageOwner("ssh://git@github.com/apple/swift-nio") == "apple")
        }

        @Test
        func `the coordinate of a GitHub URL is its owner and name without .git`() {
            #expect(Manifest.Foreign.coordinate("https://github.com/Apple/Swift-Crypto.git") == "apple/swift-crypto")
            #expect(Manifest.Foreign.coordinate("git@github.com:vapor/postgres-nio.git") == "vapor/postgres-nio")
            #expect(Manifest.Foreign.coordinate("https://github.com/swiftlang/swift-syntax/") == "swiftlang/swift-syntax")
        }
    }

    extension `Lint.Rule Tests`.`foreign package Tests`.`Edge Case` {
        @Test
        func `a URL of another host has no owner of the organization`() {
            #expect(manifestForeignPackageOwner("https://gitlab.com/rule-codes/json") == nil)
            #expect(manifestForeignPackageOwner("https://github.com/") == nil)
        }

        @Test
        func `each package outside rule-codes, swift-syntax and the exceptions is one finding`() {
            let source = """
                let package = Package(
                    name: "Fixture",
                    dependencies: [
                        .package(url: "https://github.com/rule-codes/json", branch: "main"),
                        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
                        .package(url: "https://github.com/swiftlang/swift-testing", branch: "main"),
                        .package(url: "https://github.com/apple/swift-nio", from: "2.0.0"),
                        .package(url: "https://gitlab.com/rule-codes/json", branch: "main"),
                        .package(url: "https://gitlab.com/swiftlang/swift-syntax", branch: "main"),
                    ]
                )
                """
            let observation = Lint.Rule.`foreign package`.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .error)
            #expect(observation.findings.count == 3)
            #expect(observation.findings.map { "\($0.location.line)" } == ["6", "8", "9"])
            #expect(observation.findings[0].message.hasPrefix("[foreign package] [PACKAGE-FOREIGN]:"))
        }

        @Test
        func `the rule outside the organization has a control and finds nothing`() {
            let rule = Lint.Rule.`foreign package outside the organization`
            #expect(!rule.controls.isEmpty)
            let source = "let package = Package(name: \"Fixture\", dependencies: [.package(url: \"https://github.com/apple/swift-nio\", from: \"2.0.0\")])"
            let observation = rule.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .error)
            #expect(observation.findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`foreign package Tests`.Unit {
        static func manifest(_ url: Swift.String) -> Swift.String {
            "let package = Package(name: \"Fixture\", dependencies: [.package(url: \"\(url)\", from: \"1.0.0\")])"
        }

        @Test
        func `swift-syntax in a macro package is clean`() {
            let source = """
                let package = Package(
                    name: "Fixture",
                    dependencies: [.package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0")],
                    targets: [
                        .macro(name: "Fixture Macros", dependencies: [.product(name: "SwiftSyntaxMacros", package: "swift-syntax")])
                    ]
                )
                """
            let observation = Lint.Rule.`foreign package`(exceptions: []).observe(
                Lint.Source.parsed(from: source, file: "Package.swift"),
                .error
            )
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `swift-crypto without an exception is a finding`() {
            let observation = Lint.Rule.`foreign package`(exceptions: []).observe(
                Lint.Source.parsed(from: Self.manifest("https://github.com/apple/swift-crypto.git"), file: "Package.swift"),
                .error
            )
            #expect(observation.findings.count == 1)
        }

        @Test
        func `swift-crypto with its exception is clean, and the exception names its issue`() {
            let exception = Manifest.Foreign.exceptions.first { $0.dependency == "apple/swift-crypto" }
            #expect(exception?.issue == "rule-codes/Issues#207")
            let observation = Lint.Rule.`foreign package`.observe(
                Lint.Source.parsed(from: Self.manifest("https://github.com/apple/swift-crypto.git"), file: "Package.swift"),
                .error
            )
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `every exception names an issue of rule-codes`() {
            #expect(!Manifest.Foreign.exceptions.isEmpty)
            for exception in Manifest.Foreign.exceptions {
                #expect(exception.issue.hasPrefix("rule-codes/Issues#"))
            }
        }
    }
#endif
