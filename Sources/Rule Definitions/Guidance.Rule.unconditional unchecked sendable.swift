#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `unconditional unchecked sendable`: Self {
            Self(
                "unconditional unchecked sendable",
                statement: "An `@unchecked Sendable` type lets no stored type parameter or `any P` cross threads unless it is `Sendable`.",
                reason: "Otherwise such a value crosses threads whether or not it is Sendable.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "unconstrained",
                        "this `@unchecked Sendable` lets ‹holes› cross threads whether or not it is Sendable. Constrain each stored "
                            + "type parameter to `Sendable` (`extension Box: @unchecked Sendable where T: Sendable {}`) and store `any P & "
                            + "Sendable`, or state why it never crosses with `// swift-linter:disable:next unconditional unchecked sendable` "
                            + "and a `// REASON:`."
                    )
                ],
                applies: .always,
                check: .detector(
                    sees: "an `@unchecked Sendable` on a type of the same file that stores a type parameter not constrained to "
                        + "`Sendable`, or an `any` of a protocol that does not refine it",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "generic",
                        at: "Sources/Concurrency Consumer/Box.swift",
                        "struct Box<T>: @unchecked Sendable { var value: T }"
                    ),
                    .passes(
                        "conditional extension",
                        at: "Sources/Concurrency Consumer/Box.swift",
                        "struct Box<T> { var value: T }\nextension Box: @unchecked Sendable where T: Sendable {}"
                    ),
                    .passes(
                        "noncopyable owner",
                        at: "Sources/Concurrency Consumer/Unique.swift",
                        "struct Unique<T: ~Copyable>: ~Copyable { var value: T }\n"
                            + "extension Unique: @unchecked Sendable where T: ~Copyable & Sendable {}"
                    ),
                    .breach(
                        "eraser",
                        at: "Sources/Concurrency Consumer/AnyView.swift",
                        "protocol View { func render() }\nstruct AnyView: @unchecked Sendable { let base: any View }"
                    ),
                ]
            )
        }
    }
#endif
