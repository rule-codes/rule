#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing
    import Text

    extension `Lint.Rule Tests` {
        @Suite
        struct `core import Tests` {
            @Test
            func `Foundation, a driver and the dependencies library in a core target are each flagged`() {
                let findings = Lint.Rule.`core import`.findings(
                    "import Interface\nimport Foundation\n#if canImport(SQLite)\nimport SQLite\n#endif\nimport Dependencies\n",
                    at: "Sources/Census Remote/Remote.swift"
                )
                #expect(findings.map(\.location.line) == [2, 4, 6])
                #expect(findings.first?.message.contains("`Census Remote` imports `Foundation`, Foundation") == true)
            }

            @Test
            func `Foundation in a Words target names unicode-cldr`() {
                let findings = Lint.Rule.`core import`.findings("import Foundation", at: "Sources/Census Words/Words.swift")
                #expect(findings.map(\.location.line) == [1])
                #expect(findings.first?.message.contains("formatted through unicode-cldr") == true)
                #expect(Lint.Rule.`core import`.findings("import Unicode_CLDR", at: "Sources/Census Words/Words.swift").isEmpty)
            }

            @Test
            func `an implementation target and a leaf may import Foundation`() {
                #expect(Lint.Rule.`core import`.findings("import Foundation", at: "Sources/Census Store/Store.swift").isEmpty)
                #expect(
                    Lint.Rule.`core import`.observation("import Foundation", at: "census-app/Sources/Census Words/W.swift")
                        .applicability == .inapplicable
                )
            }
        }
    }
#endif
