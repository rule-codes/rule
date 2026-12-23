#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `words value file`: Self {
            Self(
                "words value file",
                statement: "each language of a `Words` is in a file of its own.",
                reason: nil,
                basis: .judgement("V1"),
                fix: nil,
                cases: [
                    .init(
                        "shared file",
                        "each language of `‹words›` is in a file of its own. `‹name›` shares this file with the struct or with another "
                            + "language's texts; move it to `‹words›.‹name›.swift`."
                    )
                ],
                applies: .shippedTarget,
                check: .detector(
                    sees: "outside tests, the static values of a `Words` type in one file: each value beside the struct, or "
                        + "each after the first; references to another value and lists are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "two languages in one file",
                        at: "Sources/Census Words/Census.Words.english.swift",
                        "extension Census.Words {\n    public static let english = Census.Words(all: \"All\")\n"
                            + "    public static let dutch: Census.Words = .init(all: \"Alle\")\n}"
                    ),
                    .breach(
                        "a language beside the struct",
                        at: "Sources/Census Words/Census.Words.swift",
                        "extension Census {\n    public struct Words: Sendable {\n        public let all: String\n"
                            + "        public static let english = Self(all: \"All\")\n    }\n}"
                    ),
                    .passes(
                        "one language and its list",
                        at: "Sources/Census Words/Census.Words.english.swift",
                        "extension Census.Words {\n    public static let english = Census.Words(all: \"All\")\n"
                            + "    public static let all: [Census.Words] = [english]\n"
                            + "    public static let fallback: Census.Words = .english\n}"
                    ),
                ]
            )
        }
    }
#endif
