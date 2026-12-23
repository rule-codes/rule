#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `fatal error outside tests`: Self {
            Self(
                "fatal error outside tests",
                statement: "`fatalError` traps the process; library and executable sources model the failure as a typed error "
                    + "or make the state unrepresentable.",
                reason: "`fatalError` is admitted only in tests and fixtures.",
                basis: .judgement("SOURCE-FATAL-ERROR"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each `fatalError` in `Sources/`; a test support folder, an unavailable declaration and the only statement "
                        + "of a body typed `Never` are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "source",
                        at: "Sources/Idiom Consumer/Trap.swift",
                        "func f() { fatalError(\"unreachable\") }"
                    ),
                    .breach(
                        "qualified",
                        at: "Sources/Idiom Consumer/Trap.swift",
                        "func f() { Swift.fatalError() }"
                    ),
                    .passes(
                        "test",
                        at: "Tests/Idiom Consumer Tests/Trap.swift",
                        "func f() { fatalError(\"unreachable\") }"
                    ),
                    .passes(
                        "Never function body",
                        at: "Sources/Idiom Consumer/Trap.swift",
                        "func f() -> Never { fatalError(\"unreachable\") }"
                    ),
                    .passes(
                        "returned in a Swift Never function",
                        at: "Sources/Idiom Consumer/Trap.swift",
                        "func f() -> Swift.Never { return Swift.fatalError() }"
                    ),
                    .passes(
                        "Never property body",
                        at: "Sources/Idiom Consumer/Leaf.swift",
                        "struct Leaf: Parsing { var body: Never { fatalError(\"leaf\") } }"
                    ),
                    .passes(
                        "Never borrowing getter",
                        at: "Sources/Idiom Consumer/Leaf.swift",
                        "extension Example { struct Coder: Library.Utility.Coding<Int, Failure> { var body: Never { borrowing get { "
                            + "return fatalError(\"leaf\") } } } }"
                    ),
                    .passes(
                        "Never subscript body",
                        at: "Sources/Idiom Consumer/Leaf.swift",
                        "struct S { subscript(index: Int) -> Never { fatalError() } }"
                    ),
                    .passes(
                        "leaf protocol default",
                        at: "Sources/Idiom Consumer/Parsing.swift",
                        "extension Parsing where Self: ~Copyable, Body == Never { public var body: Never { borrowing get { "
                            + "fatalError(\"leaf\") } } }"
                    ),
                    .breach(
                        "Never function with more statements",
                        at: "Sources/Idiom Consumer/Trap.swift",
                        "func f() -> Never { log(); fatalError() }"
                    ),
                    .breach(
                        "Never property with more statements",
                        at: "Sources/Idiom Consumer/Leaf.swift",
                        "struct Leaf: Parsing { var body: Never { log(); fatalError() } }"
                    ),
                    .breach(
                        "branch in a Never function",
                        at: "Sources/Idiom Consumer/Trap.swift",
                        count: 2,
                        "func f(_ c: Bool) -> Never { if c { fatalError(\"a\") } else { fatalError(\"b\") } }"
                    ),
                    .breach(
                        "closure in a Never function",
                        at: "Sources/Idiom Consumer/Trap.swift",
                        "func f() -> Never { run { fatalError() } }"
                    ),
                    .breach(
                        "body of another type",
                        at: "Sources/Idiom Consumer/Leaf.swift",
                        "struct Leaf: Parsing { var body: Int { fatalError() } }"
                    ),
                    .breach(
                        "optional Never function",
                        at: "Sources/Idiom Consumer/Trap.swift",
                        "func f() -> Never? { fatalError() }"
                    ),
                    .breach(
                        "Never closure",
                        at: "Sources/Idiom Consumer/Trap.swift",
                        "let trap: () -> Never = { fatalError() }"
                    ),
                    .passes(
                        "unavailable declaration",
                        at: "Sources/Idiom Consumer/Unavailable.swift",
                        "struct S { @available(*, unavailable) init() { fatalError() } }"
                    ),
                    .passes(
                        "test support target",
                        at: "Sources/Idiom Test Support/Trap.swift",
                        "func f() { fatalError() }"
                    ),
                    .passes(
                        "member",
                        at: "Sources/Idiom Consumer/Log.swift",
                        "func f() { logger.fatalError(\"message\") }"
                    ),
                ]
            )
        }
    }
#endif
