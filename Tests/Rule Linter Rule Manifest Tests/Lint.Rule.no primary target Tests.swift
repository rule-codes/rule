#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `no primary target Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`no primary target Tests` {
        static func findings(_ source: Swift::String, file: Swift::String = "Package.swift") -> [Swift::String] {
            Lint.Rule.`no primary target`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings.map(\.message)
        }
    }

    extension `Lint.Rule Tests`.`no primary target Tests`.Unit {
        @Test
        func `a package named for a publisher's domain claims the document under the publisher`() {
            let messages = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "openai-com-chat-completions",
                    products: [.library(name: "OpenAI Chat Completions", targets: ["OpenAI Chat Completions"])],
                    targets: [.target(name: "OpenAI Chat Completions")]
                )
                """
            )
            #expect(messages.isEmpty)
        }

        @Test(arguments: [
            ("iso", "ISO", 0), ("iso-publications", "ISO", 0), ("iso-publications", "ISO Publications", 1),
            ("stripe", "Stripe", 0), ("stripe-api", "Stripe", 0), ("github-api", "GitHub API", 0), ("stripe-api", "Zebra", 1),
        ])
        func `a package of a publisher's publications or API claims the publisher's name`(
            name: Swift::String,
            target: Swift::String,
            count: Swift::Int
        ) {
            let messages = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "\(name)",
                    products: [.library(name: "\(target)", targets: ["\(target)"])],
                    targets: [.target(name: "\(target)")]
                )
                """
            )
            #expect(messages.count == count)
        }

        @Test
        func `a publication whose own name begins with app is no domain`() {
            func findings(_ target: Swift::String) -> [Swift::String] {
                `Lint.Rule Tests`.`no primary target Tests`.findings(
                    """
                    let package = Package(
                        name: "apple-app-store-connect",
                        products: [.library(name: "\(target)", targets: ["\(target)"])],
                        targets: [.target(name: "\(target)")]
                    )
                    """
                )
            }
            #expect(findings("Apple App Store Connect").isEmpty)
            #expect(findings("Apple Store Connect").count == 1)
        }

        @Test
        func `a publisher and a document that share a name claim that name once`() {
            let once = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "jsonfeed-org-json-feed",
                    products: [.library(name: "JSON Feed", targets: ["JSON Feed"])],
                    targets: [.target(name: "JSON Feed")]
                )
                """
            )
            #expect(once.isEmpty)
            let twice = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "jsonfeed-org-json-feed",
                    products: [.library(name: "Jsonfeed JSON Feed", targets: ["Jsonfeed JSON Feed"])],
                    targets: [.target(name: "Jsonfeed JSON Feed")]
                )
                """
            )
            #expect(twice.count == 1)
        }

        @Test
        func `a product named for the package that holds a target of another name is found`() {
            let messages = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "swift-kernel",
                    products: [.library(name: "Kernel", targets: ["Kernel Primitives"])],
                    targets: [.target(name: "Kernel Primitives")]
                )
                """
            )
            #expect(messages.count == 1)
            #expect(
                messages.first?.hasPrefix(
                    "[no primary target] [I4]: a library's root package has a regular target whose name claims the concept "
                        + "the package's name claims, and a library product of that name. `swift-kernel` has no regular target"
                ) == true
            )
        }

        @Test
        func `a primary target that no product exposes is found`() {
            let messages = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "swift-kernel",
                    products: [.library(name: "Kernel File", targets: ["Kernel File"])],
                    targets: [.target(name: "Kernel"), .target(name: "Kernel File", dependencies: ["Kernel"])]
                )
                """
            )
            #expect(messages.count == 1)
            #expect(messages.first?.contains("No library product exposes `Kernel`") == true)
        }

        @Test
        func `a package whose only product is a macro is found`() {
            let messages = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "swift-witness",
                    products: [.library(name: "Witness Macro", targets: ["Witness Macro"])],
                    targets: [
                        .target(name: "Witness Macro", dependencies: ["Witness Macro Plugin"]),
                        .macro(name: "Witness Macro Plugin"),
                    ]
                )
                """
            )
            #expect(messages.count == 1)
        }

        @Test
        func `a primary product that holds the primary target is clean, whatever separates the words`() {
            let messages = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "swift-file-system",
                    products: [.library(name: "File System", targets: ["File System"])],
                    targets: [.target(name: "File System")]
                )
                """
            )
            #expect(messages.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`no primary target Tests`.`Edge Case` {
        @Test
        func `a package named for a module of the platform's SDK is not asked for that target`() {
            let darwin = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "darwin",
                    products: [.library(name: "Darwin Kernel", targets: ["Darwin Kernel"])],
                    targets: [.target(name: "Darwin Kernel")]
                )
                """
            )
            #expect(darwin.isEmpty)
            let other = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "linux",
                    products: [.library(name: "Linux Kernel", targets: ["Linux Kernel"])],
                    targets: [.target(name: "Linux Kernel")]
                )
                """
            )
            #expect(other.count == 1)
        }

        @Test
        func `a package with no library product and a nested package are inapplicable`() {
            let executable = Lint.Rule.`no primary target`.observe(
                Lint.Source.parsed(
                    from: "let package = Package(name: \"swift-tool\", products: [.executable(name: \"tool\", targets: [\"Tool\"])])",
                    file: "Package.swift"
                ),
                .warning
            )
            let nested = Lint.Rule.`no primary target`.observe(
                Lint.Source.parsed(
                    from: "let package = Package(name: \"fixture\", products: [.library(name: \"A\", targets: [\"A\"])])",
                    file: "Tests/Fixtures/Package.swift"
                ),
                .warning
            )
            #expect(executable.applicability == .inapplicable)
            #expect(nested.applicability == .inapplicable)
        }

        @Test
        func `a primary product that holds other targets but not the primary target is found`() {
            let messages = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "swift-kernel",
                    products: [.library(name: "Kernel", targets: ["Kernel Core"])],
                    targets: [.target(name: "Kernel"), .target(name: "Kernel Core")]
                )
                """
            )
            #expect(messages.first?.contains("The product `Kernel` does not hold the target `Kernel`.") == true)
        }
    }

    extension `Lint.Rule Tests`.`no primary target Tests`.Unit {
        @Test(arguments: [("messagepack", "MessagePack"), ("linkedin", "LinkedIn")])
        func `a brand's own spelling is the primary target of its package`(package: Swift::String, brand: Swift::String) {
            let messages = `Lint.Rule Tests`.`no primary target Tests`.findings(
                """
                let package = Package(
                    name: "\(package)",
                    products: [.library(name: "\(brand)", targets: ["\(brand)"])],
                    targets: [.target(name: "\(brand)")]
                )
                """
            )
            #expect(messages.isEmpty, "\(brand)")
        }
    }
#endif
