#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `chained rawvalue access`: Self {
            Self(
                "chained rawvalue access",
                statement: "chaining `.rawValue.method()` (or paren-wrapped `(x.rawValue).method()`, which is semantically "
                    + "identical) escapes the typed system.",
                reason: "Prefer `.retag()` (Tier 1) / `.map()` (Tier 2) / `Type.min(a, b)` / a typed accessor exposed by the "
                    + "wrapper, per [INFRA-103]. If the wrapper IS what this site implements (typed-system bottom-out), "
                    + "escalate to supervisor and apply `// swift-linter:disable:next chained rawvalue access` with a `// "
                    + "REASON: <citation>` continuation. An enum of the package with a raw type (`enum Token: String`) "
                    + "does not fire when the receiver is a parameter of that type or is named for it: its raw value is "
                    + "its spelling, not a wrapper's storage.",
                basis: .judgement("CONV-016"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a member read on a `.rawValue`; the raw value of an enum of the package and the packages that own the "
                        + "vocabulary are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "member chain",
                        at: "Sources/Raw Value Core/ChainedAccess.swift",
                        "let normalized = value.rawValue.lowercased()"
                    ),
                    .passes(
                        "terminal access",
                        at: "Sources/Raw Value Core/TerminalAccess.swift",
                        "let raw = value.rawValue"
                    ),
                    .passes(
                        "raw-valued enum of the package",
                        at: "Sources/Raw Value Core/Token.swift",
                        "public enum Token: String { case keepAlive = \"keep-alive\" }\n"
                            + "func spelling(_ token: Token) -> String { token.rawValue.lowercased() }"
                    ),
                    .passes(
                        "raw type spelled with its module",
                        at: "Sources/Raw Value Core/Token.swift",
                        "public enum Token: Swift.String { case keepAlive = \"keep-alive\" }\n"
                            + "func spelling(_ token: Token) -> String { token.rawValue.lowercased() }"
                    ),
                    .passes(
                        "string boundary",
                        at: "Tests/Raw Value Tests/ChainExample.swift",
                        #"let example = "value.rawValue.lowercased()""#
                    ),
                ]
            )
        }
    }
#endif
