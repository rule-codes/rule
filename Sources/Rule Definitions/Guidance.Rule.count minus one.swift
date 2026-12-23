#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `count minus one`: Self {
            Self(
                "count minus one",
                statement: "`<expr>.count - 1` (or syntactic equivalents — paren-wrap `(seq.count) - 1`, cast-outside "
                    + "`Double(seq.count) - 1`, equality-flip `+ 1 == seq.count`, operand-reorder `seq.count - i - 1`) "
                    + "indicates `count: Int` not `count: Cardinal` (the typed form would not compile).",
                reason: "Use `.subtract.saturating(.one)` / `.subtract.exact(.one)` / typed `count - .one` per [INFRA-025], "
                    + "or for stdlib-Int sites where no typed surface is available either (α) use the stdlib's named idiom "
                    + "for the concept (`indices.dropLast()`, `.last`, `endIndex - 1`) or (β) escalate to supervisor and "
                    + "apply `// swift-linter:disable:next count minus one` with a `// REASON: <citation>` continuation.",
                basis: .judgement("INFRA-200"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `.count` expression minus the literal 1, and an `==` or `!=` between a `.count` expression and an "
                        + "index plus 1; a bare `count` is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "member access",
                        at: "Sources/Cardinal Consumer/MemberCount.swift",
                        "let last = values.count - 1"
                    ),
                    .passes(
                        "different literal",
                        at: "Sources/Cardinal Consumer/CountMinusTwo.swift",
                        "let remaining = values.count - 2"
                    ),
                    .passes(
                        "bare binding",
                        at: "Sources/Cardinal Consumer/BareCount.swift",
                        "let count = limit\nlet last = count - 1"
                    ),
                    .passes(
                        "lookahead guard",
                        at: "Sources/Cardinal Consumer/Lookahead.swift",
                        "if index + 1 < values.count { use(values[index + 1]) }"
                    ),
                    .passes(
                        "sum of literals",
                        at: "Sources/Cardinal Consumer/LiteralSum.swift",
                        "let whole = values.count == 1 + 2 + 1"
                    ),
                ]
            )
        }
    }
#endif
