#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `empty target`: Self {
            Self(
                "empty target",
                statement: "a regular target that declares nothing is no target: its sources hold only imports, or imports and "
                    + "namespace enums with no cases and no members, other than a target named for its package that declares "
                    + "only the namespace the package's name claims.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the sources of a regular target, reported once on its first file, or one file where there is no "
                        + "package; tests are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "re-exports only",
                        at: "Sources/Owner Glob/exports.swift",
                        "@_exported public import Owner\n@_exported public import Glob"
                    ),
                    .breach(
                        "namespace enum only",
                        at: "Sources/Owner Glob/Glob.swift",
                        "public import Owner\n\npublic enum Glob {}"
                    ),
                    .passes(
                        "declares a type",
                        at: "Sources/Owner Glob/Owner.Glob.swift",
                        "public import Owner\n\nextension Owner {\n    public struct Glob {}\n}"
                    ),
                    .passes(
                        "declares a macro",
                        at: "Sources/Owner Macro/Owner.Macro.swift",
                        "@freestanding(expression)\npublic macro stringify<T>(_ value: T) -> (T, String) = "
                            + "#externalMacro(module: \"Owner Macro Plugin\", type: \"Stringify\")"
                    ),
                    .outside(
                        "test",
                        at: "Tests/Owner Tests/exports.swift",
                        "@_exported public import Owner"
                    ),
                ]
            )
        }
    }
#endif
