#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `package cycle`: Self {
            Self(
                "package cycle",
                statement: "no two packages depend on each other, through a trait or through tests either.",
                reason: nil,
                basis: .judgement("I9"),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "the dependencies of a root manifest and the manifest of each one that is checked out; a dependency that is "
                        + "not checked out is passed over unless it names the package itself",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "a package that names itself",
                        at: "Package.swift",
                        "let package = Package(name: \"buffer\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-codes/buffer\", branch: \"main\")])"
                    ),
                    .passes(
                        "a dependency that is not checked out",
                        at: "Package.swift",
                        "let package = Package(name: \"buffer\", dependencies: ["
                            + ".package(url: \"https://github.com/rule-codes/memory\", branch: \"main\")])"
                    ),
                ]
            )
        }
    }
#endif
