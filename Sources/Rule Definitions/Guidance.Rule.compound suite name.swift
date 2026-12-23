#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `compound suite name`: Self {
            Self(
                "compound suite name",
                statement: "a test suite is a subdomain of the source type it covers, `extension Foo { @Suite struct "
                    + "<Subdomain> { ... } }`, holding only the categories Unit, Edge Case, Integration and Performance, "
                    + "or the one top-level suite of its file, named like the file: `@Suite struct \\`Foo Tests\\`` in "
                    + "`Foo Tests.swift`.",
                reason: "No compound `FooTests` name; a category sits only inside its suite. Where the extension cannot "
                    + "compile (a generic host), a top-level single-word suite such as `@Suite struct \\`Index Tests\\``.",
                basis: .judgement("SWIFT-TEST-002"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "every `@Suite` type that is not in a lawful place or not lawfully named; a top-level suite named like its "
                        + "file and ending in ` Tests` is passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "compound suite",
                        at: "Sources/Naming Core/CompoundSuite.swift",
                        "@Suite struct MemoryBufferTests {}"
                    ),
                    .passes(
                        "domain test",
                        at: "Sources/Naming Core/LeafSuite.swift",
                        "extension MemoryBuffer { @Suite struct Test {} }"
                    ),
                    .passes(
                        "canonical categories in domain test",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        "extension Foo { @Suite struct Test { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite "
                            + "struct Integration {}; @Suite(.serialized) struct Performance {} } }"
                    ),
                    .passes(
                        "category in test extension",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        "extension Foo.Test { @Suite struct Unit {} }"
                    ),
                    .breach(
                        "noncanonical category in domain test",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        "extension Foo { @Suite struct Test { @Suite struct EdgeCase {} } }"
                    ),
                    .breach(
                        "category outside a domain test",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        count: 2,
                        "@Suite struct Unit {}\nextension Foo { @Suite struct Unit {} }"
                    ),
                    .breach(
                        "category reported once at a misplaced parent",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        "@Suite struct Test { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {} }"
                    ),
                    .passes(
                        "domain template",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        "extension Foo { @Suite struct `Foo Tests` { @Suite struct Unit {}; @Suite struct `Edge Case` {}; "
                            + "@Suite struct Integration {} } }"
                    ),
                    .passes(
                        "single-word fallback without a domain",
                        at: "Tests/Naming Tests/Index Tests.swift",
                        "@Suite struct `Index Tests` { @Suite struct Unit {}; @Suite struct `Edge Case` {}; @Suite struct Integration {} }"
                    ),
                    .passes(
                        "named test subdomain",
                        at: "Tests/Naming Tests/Parser Tests.swift",
                        "extension Parser { @Suite struct Parsing { @Suite struct Unit {}; @Suite struct `Edge Case` {}; "
                            + "@Suite struct Integration {} } }\n"
                            + "extension Parser.Parsing { @Suite struct Unit {} }"
                    ),
                    .breach(
                        "noncanonical child of a named subdomain",
                        at: "Tests/Naming Tests/Parser Tests.swift",
                        "extension Parser { @Suite struct Parsing { @Suite struct Helpers {} } }"
                    ),
                    .breach(
                        "concatenated tests suite in a domain",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        "extension Foo { @Suite struct FooTests {} }"
                    ),
                    .breach(
                        "noncanonical child of a misplaced parent",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        count: 2,
                        "@Suite struct `Foo Bar Tests` { @Suite struct Helpers {} }"
                    ),
                    .passes(
                        "categories in a Test namespace enum",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        "enum `Foo Tests` {}\nextension `Foo Tests` { enum Test { @Suite struct Unit {}; @Suite struct `Edge Case` {} } }\n"
                            + "extension Foo { enum Test { @Suite struct Integration {} } }"
                    ),
                    .passes(
                        "categories in a Tests namespace extension",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        "extension `Foo Tests` { @Suite struct Unit {}; @Suite struct `Edge Case` {} }"
                    ),
                    .breach(
                        "category in another plain namespace",
                        at: "Tests/Naming Tests/Foo Tests.swift",
                        "enum Helpers { @Suite struct Unit {} }"
                    ),
                    .passes(
                        "top-level suite named like its file",
                        at: "Tests/Naming Tests/Array where Element is Byte Tests.swift",
                        "@Suite struct `Array where Element is Byte Tests` {}"
                    ),
                    .breach(
                        "narrative suite",
                        at: "Sources/Naming Core/NarrativeSuite.swift",
                        "@Suite struct `Memory Buffer Tests` {}"
                    ),
                ]
            )
        }
    }
#endif
