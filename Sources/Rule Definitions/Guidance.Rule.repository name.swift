#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {

        public static var `repository name`: Self {
            .`repository name`(standards: false, product: false)
        }

        public static var `repository name of a standards package`: Self {
            .`repository name`(standards: true, product: false)
        }

        public static var `repository name of a product`: Self {
            .`repository name`(standards: false, product: true)
        }

        public static func `repository name`(standards: Bool, product: Bool) -> Self {
            func named(_ name: String) -> String { "let package = Package(name: \"\(name)\")" }
            var examples: [Example] = []
            if standards {
                examples = [
                    .passes("a standards body", at: "Package.swift", named("incits-publications")),
                    .breach("a standards document in the plural", at: "Package.swift", named("incits-tables")),
                    .passes(
                        "a standard's own plural name",
                        at: "Package.swift",
                        "let package = Package(name: \"iana-media-types\", targets: [.target(name: \"IANA Media Types\")])"
                    ),
                ]
            }
            examples += [
                .breach("plural and a language", at: "Package.swift", count: product ? 1 : 2, named("swift-sockets")),
                standards || product
                    ? .passes("plural", at: "Package.swift", named("sockets"))
                    : .breach("plural", at: "Package.swift", named("sockets")),
                .passes("a publication's own plural name", at: "Package.swift", named("meta-threads")),
                .passes("singular", at: "Package.swift", named("socket")),
                .passes("a framework's extensions", at: "Package.swift", named("standard-library-extensions")),
                .passes("an operating system's name", at: "Package.swift", named("windows")),
                .passes("words that end in s", at: "Package.swift", named("acoustics-analysis")),
                .passes("an abbreviation that ends in s", at: "Package.swift", named("tls")),
            ]
            return Self(
                "repository name",
                statement: "a repository is named for its concept in the singular, and names no programming language; a product in "
                    + "rule-works may keep a plural name, and so may an interface whose publisher names its product in the plural "
                    + "(`meta-threads`).",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "plural",
                        "a repository is named for its concept in the singular, and names no programming language; a product in "
                            + "rule-works may keep a plural name, and so may an interface whose publisher names its product in the plural "
                            + "(`meta-threads`). `‹name›` ends in the plural `‹word›`; name the one thing."
                    ),
                    .init(
                        "language",
                        "a repository is named for its concept in the singular, and names no programming language; a product in "
                            + "rule-works may keep a plural name, and so may an interface whose publisher names its product in the plural "
                            + "(`meta-threads`). `‹name›` names the language `‹language›`; leave it out."
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the package name of the root manifest; a name with a dot, a publication's own plural name and a framework's "
                        + "extensions are passed over",
                    repair: .cheap
                ),
                examples: examples
            )
        }
    }
#endif
