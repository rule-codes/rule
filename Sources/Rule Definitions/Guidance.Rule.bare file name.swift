#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `bare file name`: Self {
            Self(
                "bare file name",
                statement: "a Swift file's name carries no backticks, and no other file of its target has the same name in other capitals.",
                reason: "Two files whose names differ only in capitals or backticks stand for two things that read as one, and macOS and "
                    + "Windows keep one of the two.",
                basis: .judgement("API-IMPL-007"),
                fix: nil,
                cases: [
                    .init("backticks", "file '‹file›.swift' has backticks in its name; name it '‹bare›.swift'"),
                    .init(
                        "clash",
                        "file '‹file›.swift' and '‹other›' differ only in capitals or backticks; mend the design, so that the two things "
                            + "they hold become one or read differently, and do not find another file name"
                    ),
                ],
                applies: .always,
                check: .detector(
                    sees: "the name of a Swift file under `Sources` or `Tests`, against the names of the other files of its target",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "static member",
                        at: "Sources/Structure Core/Lint.Rule.concurrency example.swift",
                        "extension Lint.Rule { static let `concurrency example` = 1 }"
                    ),
                    .breach(
                        "static member in backticks",
                        at: "Sources/Structure Core/Lint.Rule.`concurrency example`.swift",
                        "extension Lint.Rule { static let `concurrency example` = 1 }"
                    ),
                    .breach(
                        "function beside its type",
                        at: Lint.Place(
                            "Sources/Structure Core/Text.parse.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Structure Core/Parse/Text.Parse.swift": "extension Text { struct Parse {} }"]
                            )
                        ),
                        "extension Text { static func parse() {} }"
                    ),
                    .passes(
                        "one name in two targets",
                        at: Lint.Place(
                            "Sources/Structure Core/Text.parse.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Structure Text/Text.Parse.swift": "extension Text { struct Parse {} }"]
                            )
                        ),
                        "extension Text { static func parse() {} }"
                    ),
                ]
            )
        }
    }
#endif
