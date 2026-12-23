#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `forbidden license header`: Self {
            Self(
                "forbidden license header",
                statement: "Rule Swift source headers are forbidden.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init("header", "Rule Swift source headers are forbidden; remove the complete leading license block"),
                    .init("ambiguous", "Rule Swift source headers are forbidden; ambiguous leading license block: ‹refusal›"),
                ],
                applies: .always,
                check: .detector(sees: "the leading comment block of a file", repair: .cheap),
                examples: [
                    .breach(
                        "complete",
                        at: "Sources/Structure Core/Value.swift",
                        "// Copyright (c) 2026 Example\n"
                            + "// Licensed under Apache License v2.0\n\nstruct Value {}"
                    ),
                    .passes(
                        "ordinary comment",
                        at: "Sources/Structure Core/Value.swift",
                        "// Implementation note\nstruct Value {}"
                    ),
                    .breach(
                        "partial",
                        at: "Sources/Structure Core/Value.swift",
                        "// Licensed under Apache License v2.0\nstruct Value {}"
                    ),
                ]
            )
        }
    }
#endif
