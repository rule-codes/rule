#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `ascii identifier`: Self {
            Self(
                "ascii identifier",
                statement: "declared names are English and ASCII-only; non-ASCII text belongs in string literals, not "
                    + "identifiers.",
                reason: nil,
                basis: .judgement("SOURCE-ENGLISH-IDENTIFIER"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "the names of declarations, patterns, parameters and enum cases with a character outside ASCII, in files under "
                        + "`Sources/`; other identifiers, string literals and other files are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "accented type",
                        at: "Sources/Naming Consumer/Value.swift",
                        "public struct Rechtspersoon\u{00E9} {}"
                    ),
                    .passes(
                        "english type",
                        at: "Sources/Naming Consumer/Value.swift",
                        "public struct Entity {}"
                    ),
                    .passes(
                        "string content",
                        at: "Sources/Naming Consumer/Value.swift",
                        "let greeting = \"caf\u{00E9}\""
                    ),
                    .passes(
                        "test",
                        at: "Tests/Naming Consumer Tests/Value.swift",
                        "struct Caf\u{00E9} {}"
                    ),
                ]
            )
        }
    }
#endif
