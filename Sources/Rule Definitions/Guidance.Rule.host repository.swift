#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `host repository`: Self {
            Self(
                "host repository",
                statement: "a host repository composes product roots into one server: it depends only on product roots and on libraries of "
                    + "rule-codes, rule-forks and rule-interfaces, and has an executable target and a test target.",
                reason: nil,
                basis: .judgement("R6"),
                fix: nil,
                applies: .packageFile,
                check: .detector(
                    sees: "in the manifest of a package whose name ends in `-host`, its dependencies and whether it declares an "
                        + "executable target and a test target",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "a leaf, an outside library, no executable and no tests",
                        at: "Package.swift",
                        count: 4,
                        #"""
                        let package = Package(name: "acme-host", dependencies: [
                            .package(url: "https://github.com/acme/census-server", branch: "main"),
                            .package(url: "https://github.com/vapor/vapor", from: "4.0.0"),
                            .package(url: "https://github.com/rule-codes/http-server", branch: "main"),
                        ], targets: [.target(name: "Acme Host")])
                        """#
                    ),
                    .passes(
                        "roots and rule.codes libraries",
                        at: "Package.swift",
                        #"""
                        let package = Package(name: "acme-host", dependencies: [
                            .package(url: "https://github.com/coenttb/census", branch: "main"),
                            .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                            .package(url: "https://github.com/rule-codes/http-server", branch: "main"),
                            .package(url: "https://github.com/rule-interfaces/stripe-api", branch: "main"),
                        ], targets: [.executableTarget(name: "Acme Host"), .testTarget(name: "Acme Host Tests")])
                        """#
                    ),
                    .passes(
                        "a product is no host",
                        at: "Package.swift",
                        #"let package = Package(name: "census", dependencies: [.package(url: "https://github.com/vapor/vapor", from: "#
                            + #""4.0.0")])"#
                    ),
                ]
            )
        }
    }
#endif
