#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `closure typed throws annotation`: Self {
            Self(
                "closure typed throws annotation",
                statement: "closure inside a `throws(E)` context contains `try` but lacks an explicit `throws(E)` annotation — "
                    + "Swift 6.2 infers `any Error` and erases the typed throw.",
                reason: nil,
                basis: .judgement("API-ERR-004"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a closure with a `try` and no typed `throws` inside a typed-throws declaration; `#expect(throws:)`, "
                        + "callees that take no typed throws and a `do` that catches everything are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "inferred closure",
                        at: "Sources/Throws Consumer/InferredThrowingClosure.swift",
                        "func read<E: Swift.Error>(_ values: [Int]) throws(E) { "
                            + "_ = values.map { try load($0) } }"
                    ),
                    .passes(
                        "explicit closure",
                        at: "Sources/Throws Consumer/TypedThrowingClosure.swift",
                        "func read<E: Swift.Error>(_ values: [Int]) throws(E) { "
                            + "_ = values.map { (value: Int) throws(E) -> Int in "
                            + "try load(value) } }"
                    ),
                    .passes(
                        "expect throws boundary",
                        at: "Sources/Throws Consumer/ExpectThrows.swift",
                        "func read() throws(Read.Error) { "
                            + "#expect(throws: Read.Error.self) { try load() } }"
                    ),
                    .passes(
                        "untyped callee",
                        at: "Sources/Throws Consumer/UntypedCallee.swift",
                        "func scope<T>(_ body: () throws -> T) rethrows -> T { try body() }\n"
                            + "func read() throws(Read.Error) { _ = scope { try load() } }"
                    ),
                    .breach(
                        "typed callee",
                        at: "Sources/Throws Consumer/TypedCallee.swift",
                        "func trapping<E>(_ body: () throws(E) -> Void) throws(E) { try body() }\n"
                            + "func read() throws(Read.Error) { trapping { try load() } }"
                    ),
                ]
            )
        }
    }
#endif
