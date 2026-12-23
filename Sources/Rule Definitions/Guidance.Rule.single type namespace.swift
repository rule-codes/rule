#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `single type namespace`: Self {
            Self(
                "single type namespace",
                statement: "caseless-enum namespace contains exactly one nested type — that's a *variant label*, not a "
                    + "namespace.",
                reason: "Promote the inner type and nest the label under its parent: `extension <InnerType> { public struct "
                    + "<Label> { ... } }`.",
                basis: .judgement("API-NAME-001a"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "an enum without cases whose only members are one type and typealiases; a file under a `Tests` directory is "
                        + "passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "one type",
                        at: "Sources/Naming Core/SingleNestedType.swift",
                        "public enum Cooperative { public struct Executor {} }"
                    ),
                    .passes(
                        "one type in tests",
                        at: "Tests/Naming Core Tests/SingleNestedType.swift",
                        "public enum Cooperative { public struct Executor {} }"
                    ),
                    .passes(
                        "two types",
                        at: "Sources/Naming Core/TwoNestedTypes.swift",
                        "public enum Cooperative { public struct Executor {}; public struct Scheduler {} }"
                    ),
                    .passes(
                        "inhabited enum",
                        at: "Sources/Naming Core/InhabitedEnum.swift",
                        "public enum State { case ready; public struct Metadata {} }"
                    ),
                ]
            )
        }
    }
#endif
