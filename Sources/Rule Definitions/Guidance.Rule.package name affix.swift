#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `package name affix`: Self {
            Self(
                "package name affix",
                statement: "a package is named for its concept alone, with no `swift-` prefix and no `-standard` suffix.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "the name a manifest gives its package",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "prefix",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-census\")"
                    ),
                    .breach(
                        "suffix",
                        at: "census-standard/Package.swift",
                        "let package = Package(name: \"census-standard\")"
                    ),
                    .passes(
                        "concept alone",
                        at: "Package.swift",
                        "let package = Package(name: \"census\")"
                    ),
                ]
            )
        }
    }
#endif
