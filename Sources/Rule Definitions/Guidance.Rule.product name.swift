#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `product name`: Self {
            Self(
                "product name",
                statement: "a library product that is not the primary product is named `<Primary> <Role>`.",
                reason: nil,
                basis: .judgement("I4"),
                fix: nil,
                applies: .all([.manifest, .atPackageRoot]),
                check: .detector(
                    sees: "the names of the library products of a root manifest beside the name of its primary product; a manifest with "
                        + "no primary product is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "without the primary name",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                            + ".library(name: \"Glob Support\", targets: [\"Glob Support\"])], targets: ["
                            + ".target(name: \"Owner\"), .target(name: \"Glob Support\")])"
                    ),
                    .passes(
                        "primary and role",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                            + ".library(name: \"Owner Glob\", targets: [\"Owner Glob\"]), "
                            + ".library(name: \"Owner Test Support\", targets: [\"Owner Test Support\"])], targets: ["
                            + ".target(name: \"Owner\"), .target(name: \"Owner Glob\"), .target(name: \"Owner Test Support\")])"
                    ),
                    .breach(
                        "glued to the primary name",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner\", targets: [\"Owner\"]), "
                            + ".library(name: \"OwnerGlob\", targets: [\"OwnerGlob\"])], targets: ["
                            + ".target(name: \"Owner\"), .target(name: \"OwnerGlob\")])"
                    ),
                    .outside(
                        "without a primary product",
                        at: "Package.swift",
                        "let package = Package(name: \"swift-owner\", products: ["
                            + ".library(name: \"Owner Kernel\", targets: [\"Owner Kernel\"]), "
                            + ".library(name: \"Glob Support\", targets: [\"Glob Support\"])], targets: ["
                            + ".target(name: \"Owner Kernel\"), .target(name: \"Glob Support\")])"
                    ),
                ]
            )
        }
    }
#endif
