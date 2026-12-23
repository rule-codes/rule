#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `intermediate binding then return`: Self {
            Self(
                "intermediate binding then return",
                statement: "`let <name> = <expr>; return <name>` adds mechanism.",
                reason: "Return the expression directly: `return <expr>`. The binding is justified only when the name "
                    + "communicates domain knowledge the expression doesn't, or when the value is consumed more than once "
                    + "— neither applies here. (An explicitly-typed binding, `let <name>: T = <expr>`, is exempt — the "
                    + "annotation itself is a domain/intent signal.)",
                basis: .judgement("IMPL-EXPR-001"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `let` without a written type that the next statement returns by name; a `let` with a type is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "redundant",
                        at: "Sources/Idiom Core/IntermediateReturn.swift",
                        "func value() -> Int { let result = compute(); return result }"
                    ),
                    .passes(
                        "annotated",
                        at: "Sources/Idiom Core/AnnotatedReturn.swift",
                        "func value() -> Int { let result: Int = compute(); return result }"
                    ),
                    .passes(
                        "direct",
                        at: "Sources/Idiom Core/DirectReturn.swift",
                        "func value() -> Int { return compute() }"
                    ),
                ]
            )
        }
    }
#endif
