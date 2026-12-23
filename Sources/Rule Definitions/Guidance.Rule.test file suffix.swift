#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `test file suffix`: Self {
            Self(
                "test file suffix",
                statement: "a test file's name ends in ' Tests.swift'.",
                reason: nil,
                basis: .judgement("TEST-009"),
                fix: nil,
                cases: [
                    .init("suffix", "test file '‹file›.swift' must end in ' Tests.swift'; rename to '‹renamed›.swift'")
                ],
                applies: .always,
                check: .detector(
                    sees: "the name of a file under `Tests/` that declares a `@Test` function or a `@Suite` type; an upstream package and "
                        + "hidden folders are passed over",
                    repair: .cheap
                ),
                examples: [
                    .passes(
                        "upstream licensed package",
                        at: Lint.Place(
                            "Tests/Testing Tests/ValueTests.swift",
                            beside: Lint.Place.Surroundings(
                                license: .text("MIT License\n\nCopyright (c) 2025 Point-Free, Inc.\n\nPermission is hereby granted")
                            )
                        ),
                        "@Suite struct ValueTests {}"
                    ),
                    .breach(
                        "joined suffix",
                        at: "Tests/Testing Tests/ValueTests.swift",
                        "@Suite struct ValueTests {}"
                    ),
                    .passes(
                        "spaced suffix",
                        at: "Tests/Testing Tests/Value Tests.swift",
                        "@Suite struct `Value Tests` {}"
                    ),
                    .passes(
                        "production scope",
                        at: "Sources/Testing Support/ValueTests.swift",
                        "@Suite struct ValueTests {}"
                    ),
                ]
            )
        }
    }
#endif
