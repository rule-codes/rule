#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `windows path name Tests` {
            @Suite struct Unit {}
        }
    }

    extension `Lint.Rule Tests`.`windows path name Tests` {
        static func findings(file: String) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: "struct Value {}", file: Lint.Source.Name(file))
            return Lint.Rule.`windows path name`.observe(parsed, .error).findings
        }
    }

    extension `Lint.Rule Tests`.`windows path name Tests`.Unit {
        @Test(arguments: ["<", ">", ":", "\"", "|", "?", "*"])
        func `a refused character in a file name fires`(character: String) {
            let findings = `Lint.Rule Tests`.`windows path name Tests`.findings(
                file: "Sources/X/Value\(character)Name.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "windows path name")
            #expect(findings.first?.message.contains("`\(character)`") == true)
        }

        @Test
        func `a refused character in a directory name fires`() {
            let findings = `Lint.Rule Tests`.`windows path name Tests`.findings(
                file: "Tests/Tree Tests/__TreeNChildSlot<2>/Value.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `a directory that ends in a space fires`() {
            let findings = `Lint.Rule Tests`.`windows path name Tests`.findings(file: "Sources/X /Value.swift")
            #expect(findings.first?.message.contains("ends in a space") == true)
        }

        @Test
        func `a directory that ends in a dot fires`() {
            let findings = `Lint.Rule Tests`.`windows path name Tests`.findings(file: "Sources/X./Value.swift")
            #expect(findings.first?.message.contains("ends in a dot") == true)
        }

        @Test(arguments: [
            "CON.swift", "prn.swift", "Aux.swift", "NUL", "COM1.swift", "com9.swift", "LPT1.swift", "lpt9",
            "CON.Value.swift",
        ])
        func `a reserved device name fires with or without an extension`(name: String) {
            let findings = `Lint.Rule Tests`.`windows path name Tests`.findings(file: "Sources/X/\(name)")
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("reserved device name") == true)
        }

        @Test
        func `a reserved device name as a directory fires`() {
            let findings = `Lint.Rule Tests`.`windows path name Tests`.findings(file: "Tests/aux/Value Tests.swift")
            #expect(findings.count == 1)
        }

        @Test
        func `a path under a nested Sources fires`() {
            let findings = `Lint.Rule Tests`.`windows path name Tests`.findings(
                file: "Experiments/probe/Sources/X/Bool?.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`windows path name Tests`.Unit {
        @Test(arguments: [
            "Sources/X/Value.swift",
            "Sources/X/Array where Element Comparable.swift",
            "Sources/X/Console.swift",
            "Sources/X/COM10.swift",
            "Sources/X/LPT0.swift",
            "Sources/X/Auxiliary.swift",
            "Sources/X/Value+CON.swift",
            "Tests/X Tests/Value Tests.swift",
        ])
        func `a name Windows accepts is clean`(file: String) {
            #expect(`Lint.Rule Tests`.`windows path name Tests`.findings(file: file).isEmpty)
        }

        @Test
        func `a path outside Sources and Tests is clean`() {
            #expect(`Lint.Rule Tests`.`windows path name Tests`.findings(file: "Scripts/What?.swift").isEmpty)
        }
    }
#endif
