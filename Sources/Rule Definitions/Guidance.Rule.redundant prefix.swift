#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `redundant prefix`: Self {
            Self(
                "redundant prefix",
                statement: "nested declaration name has a redundant prefix that matches the enclosing namespace.",
                reason: "Drop the prefix — the containing type already supplies the context.",
                basis: .judgement("API-NAME-013"),
                fix: nil,
                applies: .not(.path(containing: "/Generated/")),
                check: .detector(
                    sees: "every nested struct, class, enum, actor or protocol whose name starts with the name of the enclosing type or "
                        + "extension, followed by a capital; top-level declarations are passed over; so is a file under a folder named Generated",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "nested name",
                        at: "Sources/Naming Core/NestedPrefix.swift",
                        "enum Walk { struct WalkOptions {} }"
                    ),
                    .passes(
                        "nested leaf",
                        at: "Sources/Naming Core/NestedLeaf.swift",
                        "enum Walk { struct Options {} }"
                    ),
                    .passes(
                        "top level",
                        at: "Sources/Naming Core/TopLevel.swift",
                        "struct WalkOptions {}"
                    ),
                    .outside(
                        "in a generated file",
                        at: "Sources/Vendor/Generated/Vendor.Types.1.swift",
                        "extension Domain { public struct DomainRecord {} }"
                    ),
                ]
            )
        }
    }
#endif
