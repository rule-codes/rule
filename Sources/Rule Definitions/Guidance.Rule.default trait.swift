#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `default trait`: Self {
            .`default trait`(upstream: nil)
        }

        public static func `default trait`(upstream: Set<String>?) -> Self {
            let examples: [Example]
            if let upstream {
                let listed = upstream.sorted().map { "\"\($0)\"" }.joined(separator: ", ")
                let declared = upstream.sorted().map { ".trait(name: \"\($0)\"), " }.joined()
                let beyond: String = "\(listed.isEmpty ? "" : listed + ", ")\"Beyond Upstream\""
                examples = [
                    .passes(
                        "as upstream",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", traits: [\(declared).default(enabledTraits: [\(listed)])])"
                    ),
                    .breach(
                        "beyond upstream",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", traits: [\(declared).trait(name: \"Beyond Upstream\"), "
                            + ".default(enabledTraits: [\(beyond)])])"
                    ),
                ]
            } else {
                examples = [
                    .breach(
                        "declared",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", traits: ["
                            + ".trait(name: \"Parser\"), .default(enabledTraits: [\"Parser\"])])"
                    ),
                    .passes("none", at: "Package.swift", "let package = Package(name: \"Fixture\", traits: [.trait(name: \"Parser\")])"),
                    .passes(
                        "dependency request",
                        at: "Package.swift",
                        "let package = Package(name: \"Fixture\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-codes/manifest\", "
                            + "branch: \"main\", traits: [.defaults, \"Parser\"])])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let trait = Trait.default(enabledTraits: [\"Parser\"])"
                    ),
                ]
            }
            return Self(
                "default trait",
                statement: "a package must not declare default traits; every consumer requests the traits it uses explicitly.",
                reason: nil,
                basis: .judgement("PACKAGE-DEFAULT-TRAIT"),
                fix: nil,
                cases: [
                    .init(
                        "fork",
                        "a package must not declare default traits; every consumer requests the traits it uses explicitly. A fork may "
                            + "declare only its upstream's default traits: [‹traits›]."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "each `.default(enabledTraits:)` of a package manifest; in a fork one that declares exactly the upstream's "
                        + "traits is passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
