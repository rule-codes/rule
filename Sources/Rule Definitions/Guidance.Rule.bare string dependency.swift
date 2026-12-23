#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `bare string dependency`: Self {
            Self(
                "bare string dependency",
                statement: "a target dependency must use a typed accessor — `.target(name:)` for a same-package target, "
                    + "`.product(name:package:)` for a product — never a bare string.",
                reason: "SwiftPM resolves a bare string as `.byName`, which binds to whatever it resolves first.",
                basis: .judgement(nil),
                fix: nil,
                applies: .manifest,
                check: .detector(
                    sees: "the `dependencies:` of each target of a manifest, where a string literal, `.byName`, or a constant or "
                        + "accessor that stands for one is reported",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "manifest string",
                        at: "Package.swift",
                        "let target = Target.target(name: \"Consumer\", dependencies: [\"Owner\"])"
                    ),
                    .passes(
                        "manifest target",
                        at: "Package.swift",
                        "let target = Target.target(name: \"Consumer\", "
                            + "dependencies: [.target(name: \"Owner\")])"
                    ),
                    .passes(
                        "versioned manifest typed target",
                        at: "Package@swift-6.4.swift",
                        "let target = Target.target(name: \"Consumer\", "
                            + "dependencies: [.target(name: \"Owner\")])"
                    ),
                    .breach(
                        "accessor hiding string",
                        at: "Package.swift",
                        "extension Target.Dependency { static var owner: Self { \"Owner\" } }; "
                            + "let target = Target.target(name: \"Consumer\", dependencies: [.owner])"
                    ),
                ]
            )
        }
    }
#endif
