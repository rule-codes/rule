#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `manifest naming grammar`: Self {
            .`manifest naming grammar`(addresses: false)
        }

        public static func `manifest naming grammar`(addresses: Bool) -> Self {
            let address = "let package = Package(name: \"nl.example.org\")"
            return Self(
                "manifest naming grammar",
                statement: "A package name is a kebab-case slug, and product and target names use the spaced Nest.Name form.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "slug",
                        "package name '‹name›' is not a kebab-case slug — the package name must match `[a-z0-9]+(-[a-z0-9]+)*` "
                            + "(e.g. `rule-application`)"
                    ),
                    .init(
                        "concatenated",
                        "declared name '‹name›' contains concatenated ‹noun› ‹words› — product and target names use the spaced Nest.Name "
                            + "form (e.g. `Rule Architecture CLI`, not `RuleArchitectureCLI`)"
                    ),
                    .init(
                        "path segment",
                        "target '‹name›' declares path segment '‹segment›', which differs from the target name only by spacing — the "
                            + "directory name must correspond exactly to the declared spaced target name"
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the package name, and the name and path of each declared product and target; the names a target takes from "
                        + "another package are passed over",
                    repair: .cheap
                ),
                examples: [
                    addresses
                        ? .passes("package named for an address", at: "Package.swift", address)
                        : .breach("package named for an address", at: "Package.swift", address),
                    .breach("empty label", at: "Package.swift", "let package = Package(name: \"example..org\")"),
                    .breach(
                        "concatenated target",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-example\", " + "targets: [.executableTarget(name: \"RuleArchitectureCLI\")] )"
                    ),
                    .passes(
                        "spaced target",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-example\", " + "targets: [.executableTarget(name: \"Rule Architecture CLI\")] )"
                    ),
                    .breach(
                        "reported once at the declaration",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-example\", targets: ["
                            + ".target(name: \"QueueDoubleEnded\"), "
                            + ".target(name: \"Consumer\", dependencies: [.target(name: \"QueueDoubleEnded\")]), "
                            + ".testTarget(name: \"Consumer Tests\", dependencies: [.target(name: \"QueueDoubleEnded\")])])"
                    ),
                    .passes(
                        "upstream product",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-example\", "
                            + "targets: [.target(name: \"Consumer\", dependencies: "
                            + "[.product(name: \"OrderedCollections\", package: \"swift-collections\")])])"
                    ),
                ]
            )
        }
    }
#endif
