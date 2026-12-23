#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `foreign package`: Self {
            .`foreign package`(judged: true)
        }

        public static var `foreign package outside the organization`: Self {
            .`foreign package`(judged: false)
        }

        public static func `foreign package`(judged: Bool) -> Self {
            let examples: [Example]
            if judged {
                examples = [
                    .breach(
                        "of another organization",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/pointfreeco/swift-dependencies.git\", from: \"1.0.0\")])"
                    ),
                    .passes(
                        "of a temporary exception",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/apple/swift-crypto.git\", from: \"3.0.0\")])"
                    ),
                    .passes(
                        "of the toolchain",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/swiftlang/swift-syntax.git\", \"604.0.0\"..<\"605.0.0\")])"
                    ),
                    .breach(
                        "of the toolchain beside swift-syntax",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/swiftlang/swift-testing\", branch: \"main\")])"
                    ),
                    .breach(
                        "of a fork",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-forks/pointfreeco-swift-clocks\", branch: \"main\")])"
                    ),
                    .breach(
                        "over ssh",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"git@github.com:openai/openai-swift.git\", branch: \"main\")])"
                    ),
                    .passes(
                        "of the organization",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-codes/json\", branch: \"main\"), "
                            + ".package(url: \"https://github.com/rule-codes/text.git\", branch: \"main\", traits: [\"Byte\"])])"
                    ),
                    .passes(
                        "by path",
                        at: "Tests/Package.swift",
                        "let package = Package(name: \"testing\", dependencies: [.package(path: \"..\")])"
                    ),
                    .outside(
                        "outside a manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let dependency = Package.Dependency.package(url: \"https://github.com/apple/swift-nio\", branch: \"main\")"
                    ),
                ]
            } else {
                examples = [
                    .outside(
                        "outside the organization",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/apple/swift-nio.git\", from: \"2.0.0\")])"
                    )
                ]
            }
            return Self(
                "foreign package",
                statement: "a package of rule-codes names only packages of rule-codes, "
                    + "`.package(url: \"https://github.com/rule-codes/<name>\", …)`, and swiftlang/swift-syntax for macros.",
                reason: "Every other library from outside is given again as a rule-codes package, and nothing in the fleet depends on a "
                    + "fork of rule-forks. An outside package that waits for its replacement is a temporary exception in "
                    + "`Manifest.Foreign.exceptions`, naming the issue that replaces it.",
                basis: .judgement("PACKAGE-FOREIGN"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each `.package(url:)` of a manifest of a repository of rule-codes; paths, the admitted packages and the "
                        + "temporary exceptions are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
