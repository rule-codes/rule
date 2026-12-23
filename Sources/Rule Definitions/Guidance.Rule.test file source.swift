#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `test file source`: Self {
            Self(
                "test file source",
                statement: "A test file is named for the source file it tests: `F Tests.swift` for `F.swift`, in the same folder.",
                reason: "Move each test to the file of the outermost declaration it calls.",
                basis: .judgement(nil),
                fix: nil,
                cases: [
                    .init(
                        "no source",
                        "no source file is named `‹file›.swift`. A test file is named for the source file it tests: `F Tests.swift` "
                            + "for `F.swift`, in the same folder. Move each test to the file of the outermost declaration it calls."
                    ),
                    .init("other folder", "`‹file›.swift` is in ‹place›, so its test file belongs in the same folder of `‹base›`."),
                ],
                applies: .always,
                check: .detector(
                    sees: "the name and folder of a test file that declares a test or suite, against the source files of the target it tests",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "in the same folder",
                        at: Lint.Place(
                            "Tests/Fixture Tests/Collections/Stack Tests.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Fixture/Collections/Stack.swift": "public struct Stack {}"]
                            )
                        ),
                        "@Suite struct `Stack Tests` {}"
                    ),
                    .breach(
                        "in another folder",
                        at: Lint.Place(
                            "Tests/Fixture Tests/Stack Tests.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Fixture/Collections/Stack.swift": "public struct Stack {}"]
                            )
                        ),
                        "@Suite struct `Stack Tests` {}"
                    ),
                    .breach(
                        "named for a topic",
                        at: Lint.Place(
                            "Tests/Fixture Tests/Security Tests.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Fixture/Stack.swift": "public struct Stack {}"]
                            )
                        ),
                        "@Suite struct `Security Tests` {}"
                    ),
                    .passes(
                        "with a raw identifier",
                        at: Lint.Place(
                            "Tests/Fixture Tests/Stack.pop first Tests.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Fixture/Stack.pop first.swift": "extension Stack {}"]
                            )
                        ),
                        "@Suite struct `Stack.pop first Tests` {}"
                    ),
                    .passes(
                        "helpers only",
                        at: Lint.Place(
                            "Tests/Fixture Tests/Log.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Fixture/Stack.swift": "public struct Stack {}"]
                            )
                        ),
                        "struct Log {}"
                    ),
                    .passes(
                        "of a journey",
                        at: Lint.Place(
                            "Tests/Shop Journeys/Shop.MCP Tests.swift",
                            beside: Lint.Place.Surroundings(
                                files: ["Sources/Shop MCP/Shop.MCP.swift": "extension Shop { public enum MCP {} }"]
                            )
                        ),
                        "@Suite struct `Shop.MCP Tests` {}"
                    ),
                ]
            )
        }
    }
#endif
