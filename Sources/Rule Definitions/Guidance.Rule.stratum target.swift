#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `stratum target`: Self {
            Self(
                "stratum target",
                statement: "a target named `<X> Primitive`, `<X> Core`, `<X> Shared`, `<X> Protocol` or `<X> Namespace`, where `<X>` "
                    + "claims the package, another of its targets or a public type it declares, is a stratum, and a stratum is never "
                    + "a target.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "the names of the regular targets of a manifest that end in a stratum word, beside the package's name, its "
                        + "other targets and its public types",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "core of the primary target",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                            + ".library(name: \"Owner Core\", targets: [\"Owner Core\"])], targets: ["
                            + ".target(name: \"Owner Core\"), .target(name: \"Owner\", dependencies: [\"Owner Core\"])])"
                    ),
                    .passes(
                        "a part's own name",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-sigma\", products: ["
                            + ".library(name: \"Sigma\", targets: [\"Sigma\"]), "
                            + ".library(name: \"Sigma Dublin Core\", targets: [\"Sigma Dublin Core\"])], targets: ["
                            + ".target(name: \"Sigma\"), .target(name: \"Sigma Dublin Core\", dependencies: [\"Sigma\"])])"
                    ),
                    .breach(
                        "macro implementation",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"])], targets: ["
                            + ".target(name: \"Owner\", dependencies: [\"Owner Macro\"]), "
                            + ".macro(name: \"Owner Macro\", dependencies: [\"Owner Macro Core\"]), "
                            + ".target(name: \"Owner Macro Core\")])"
                    ),
                    .outside(
                        "outside manifest",
                        at: "Sources/Fixture/Fixture.swift",
                        "let target = Target.target(name: \"Owner Core\")"
                    ),
                ]
            )
        }
    }
#endif
