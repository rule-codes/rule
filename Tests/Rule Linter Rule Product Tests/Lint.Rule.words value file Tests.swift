#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing
    import Text

    extension `Lint.Rule Tests` {
        @Suite
        struct `words value file Tests` {
            @Test
            func `the second language of a file is flagged and a file with one language is not`() {
                let findings = Lint.Rule.`words value file`.findings(
                    "extension Census.Words {\n    public static let english = Census.Words(all: \"All\")\n"
                        + "    public static var dutch: Self { .init(all: \"Alle\") }\n}",
                    at: "Sources/Census Words/Census.Words.english.swift"
                )
                #expect(findings.map(\.location.line) == [3])
                #expect(findings.first?.message.contains("`Census.Words.dutch.swift`") == true)
                #expect(
                    Lint.Rule.`words value file`.findings(
                        "extension Census.Words {\n    public static let english = Census.Words(all: \"All\")\n}",
                        at: "Sources/Census Words/Census.Words.english.swift"
                    ).isEmpty
                )
            }
        }
    }
#endif
