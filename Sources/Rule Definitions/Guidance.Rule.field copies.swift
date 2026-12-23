#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `field copies`: Self {
            Self(
                "field copies",
                statement: "Five or more fields in a row are written by a macro, not copied by name.",
                reason: "`@Memberwise` (rule-codes/product, trait Macro) writes such an initializer, and `@Mapped` (rule-codes/sql) "
                    + "writes the conversion of a row both ways.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "parameters",
                        "‹count› parameters in a row are stored under their own names. `@Memberwise` (rule-codes/product, trait Macro) "
                            + "writes this initializer. It cannot yet write one where a `let` has a default in the initializer; that one "
                            + "stays."
                    ),
                    .init(
                        "value",
                        "‹count› fields in a row are copied by name from `‹base›` in a file with the row of a table. `@Mapped` "
                            + "(rule-codes/sql) writes the conversion both ways, with `@Convert` on a column of another type. It cannot yet "
                            + "write a row with a column that the value lacks; that one stays."
                    ),
                ],
                applies: .all([.not(.tests), .not(.path(containing: "/Generated/"))]),
                check: .detector(
                    sees: "five or more fields in a row stored from parameters in a struct's initializer, or, in a file with `@Table` "
                        + "or `@Selection`, copied by name from one value; shorter runs are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "in an initializer",
                        at: "Sources/Idiom Core/Value.swift",
                        "struct S { init(a: Int, b: Int, c: Int, d: Int, e: Int) { self.a = a; self.b = b; self.c = c; self.d = d; "
                            + "self.e = e } }"
                    ),
                    .breach(
                        "in an argument list",
                        at: "Sources/Idiom Core/Row.swift",
                        "@Table struct R {}; func f(_ r: R) -> V { V(a: r.a, b: r.b, c: .init(r.c), d: r.d, e: r.e) }"
                    ),
                    .passes(
                        "between two values",
                        at: "Sources/Idiom Core/Value Copy.swift",
                        "func f(_ r: R) -> V { V(a: r.a, b: r.b, c: r.c, d: r.d, e: r.e) }"
                    ),
                    .passes(
                        "of four fields",
                        at: "Sources/Idiom Core/Four.swift",
                        "@Table struct R {}; func f(_ r: R) -> V { V(a: r.a, b: r.b, c: r.c, d: r.d) }"
                    ),
                    .outside(
                        "in a test target",
                        at: "Tests/Idiom Core Tests/Row Tests.swift",
                        "func f(_ r: R) -> V { V(a: r.a, b: r.b, c: r.c, d: r.d, e: r.e) }"
                    ),
                ]
            )
        }
    }
#endif
