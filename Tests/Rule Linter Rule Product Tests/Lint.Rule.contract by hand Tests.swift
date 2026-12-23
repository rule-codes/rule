#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing
    import Text

    extension `Lint.Rule Tests` {
        @Suite
        struct `contract by hand Tests` {
            @Test
            func `a Remote that builds a derived contract by closures is flagged on the line that builds it`() {
                let findings = Lint.Rule.`contract by hand`.findings(
                    "extension Census.Directory: HTTP.Interface {}\n"
                        + "let directory = Census.Directory(home: { () async throws(Absence) -> Home in fatalError() })\n",
                    at: "Sources/Census Remote/Census.Directory.swift"
                )
                #expect(findings.map(\.location.line) == [2])
                #expect(findings.first?.message.contains("`Census.Directory(sending:)` is its client") == true)
            }

            @Test
            func `a contract with no derived form and a target other than Remote may be built by closures`() {
                #expect(
                    Lint.Rule.`contract by hand`.findings(
                        "let directory = Census.Directory(home: { () async throws(Absence) -> Home in fatalError() })",
                        at: "Sources/Census Remote/Census.Directory.swift"
                    ).isEmpty
                )
                #expect(
                    Lint.Rule.`contract by hand`.findings(
                        "extension Census.Directory: HTTP.Interface {}\n"
                            + "let directory = Census.Directory(home: { () async throws(Absence) -> Home in fatalError() })",
                        at: "Sources/Census Store/Census.Directory.swift"
                    ).isEmpty
                )
            }
        }
    }
#endif
