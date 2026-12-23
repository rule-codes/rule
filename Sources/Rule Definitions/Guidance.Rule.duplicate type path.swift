#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `duplicate type path`: Self {
            Self(
                "duplicate type path",
                statement: "one package declares a public type path once, a path in a constrained extension together with the "
                    + "extension's requirements.",
                reason: nil,
                basis: .judgement(nil),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "each public declaration other than a macro, against the earlier ones of the package's regular "
                        + "targets; tests are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "twice in one file",
                        at: "Sources/Owner/Owner.Error.swift",
                        "extension Owner {\n    public struct Error: Swift.Error {}\n}\n"
                            + "extension Owner {\n    public enum Error: Swift.Error {}\n}"
                    ),
                    .passes(
                        "differently constrained extensions",
                        at: "Sources/Owner/Box.Error.swift",
                        "extension Box where Element: Equatable {\n    public struct Error: Swift.Error {}\n}\n"
                            + "extension Box where Element: Hashable {\n    public struct Error: Swift.Error {}\n}"
                    ),
                    .passes(
                        "alternate conditional branches",
                        at: "Sources/Owner/Owner.swift",
                        "#if os(macOS)\npublic struct Owner {}\n#else\npublic struct Owner {}\n#endif"
                    ),
                    .passes(
                        "internal",
                        at: "Sources/Owner/Owner.Cache.swift",
                        "extension Owner {\n    struct Cache {}\n}\nextension Owner {\n    struct Cache {}\n}"
                    ),
                    .passes(
                        "overloaded macro",
                        at: "Sources/Owner/Macros.swift",
                        "@freestanding(expression)\npublic macro column(_ name: String) -> Int = "
                            + "#externalMacro(module: \"M\", type: \"C\")\n@freestanding(expression)\n"
                            + "public macro column(_ index: Int) -> Int = #externalMacro(module: \"M\", type: \"C\")"
                    ),
                    .outside(
                        "tests",
                        at: "Tests/Owner Tests/Owner.Fixture.swift",
                        "extension Owner {\n    public struct Fixture {}\n}\nextension Owner {\n    public struct Fixture {}\n}"
                    ),
                ]
            )
        }
    }
#endif
