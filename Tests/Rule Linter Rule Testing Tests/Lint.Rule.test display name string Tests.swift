#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `test display name string Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`test display name string Tests` {
        static func findings(
            in source: String,
            file: String = "Tests/X/Thing Tests.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`test display name string`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`test display name string Tests`.Unit {
        @Test
        func `Test with a could-be-identifier display string is flagged`() {
            let source = """
                @Test("init creates empty buffer")
                func x() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message == Lint.Rule.`test display name string`.definition?.message(case: "display name"))
        }

        @Test
        func `Suite with a could-be-identifier display string is flagged`() {
            let source = """
                @Suite("Parsing behaviour")
                struct Parsing {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Suite display string alongside a retained trait is flagged`() {
            let source = """
                @Suite("Performance", .serialized)
                struct Performance {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `qualified @Testing_Test with a display string is flagged`() {
            let source = """
                @Testing.Test("round trips")
                func x() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `enum, class and actor suites with display strings are each flagged`() {
            let source = """
                @Suite("first") enum A {}
                @Suite("second") final class B {}
                @Suite("third") actor C {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.count == 3)
        }
    }

    extension `Lint.Rule Tests`.`test display name string Tests`.Unit {
        @Test
        func `Test display string duplicating its own name is the compile-error shape`() {
            let source = """
                @Test("init creates empty buffer")
                func `init creates empty buffer`() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message == Lint.Rule.`test display name string`.definition?.message(case: "duplicate"))
        }

        @Test
        func `Suite display string duplicating its own name is the compile-error shape`() {
            let source = """
                @Suite("Domain Standard Tests", .serialized)
                struct `Domain Standard Tests` {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message == Lint.Rule.`test display name string`.definition?.message(case: "duplicate"))
        }
    }

    extension `Lint.Rule Tests`.`test display name string Tests`.Unit {
        @Test
        func `display string with a different backticked name still fires under the general shape`() {
            let source = """
                @Test("init creates empty buffer")
                func `construction from UInt`() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.count == 1)
            #expect(findings.first?.message == Lint.Rule.`test display name string`.definition?.message(case: "display name"))
        }
    }

    extension `Lint.Rule Tests`.`test display name string Tests`.Unit {
        @Test
        func `backticked name with no display string is permitted`() {
            let source = """
                @Test
                func `init creates empty buffer`() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `attribute carrying only traits is permitted`() {
            let source = """
                @Suite(.serialized)
                struct `Performance` {}

                @Test(.tags(.fast))
                func `comparison`() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `string literal in a non-testing attribute is not flagged`() {
            let source = """
                @available(*, deprecated, message: "use the other one")
                func helper() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `labelled string argument is not a display name`() {
            let source = """
                @Test(arguments: ["a", "b"])
                func `parses each input`(input: String) {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`test display name string Tests`.Unit {
        @Test
        func `display string containing a backtick is exempt`() {
            let source = """
                @Test("the `Test` attribute")
                func x() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `display string containing an escape is exempt`() {
            let source = #"""
                @Test("line one\nline two")
                func x() {}
                """#
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `interpolated display string is exempt`() {
            let source = #"""
                @Test("case \(index) of many")
                func x() {}
                """#
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `empty and all-space display strings are exempt`() {
            let source = """
                @Test("")
                func x() {}

                @Test("   ")
                func y() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `all-operator-character display string is exempt`() {
            let source = """
                @Test("<=>")
                func x() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `display string mixing operator characters with letters still fires`() {
            let source = """
                @Test("a <= b")
                func x() {}
                """
            let findings = `Lint.Rule Tests`.`test display name string Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`test display name string Tests`.Unit {
        @Test
        func `this suite's own declaration shape produces no findings`() {
            let clean = """
                extension Lint.Rule {
                  @Suite
                  struct `test display name string Tests` {
                    @Suite struct Unit {}
                  }
                }
                """
            #expect(`Lint.Rule Tests`.`test display name string Tests`.findings(in: clean).isEmpty)

            let dirty = """
                extension Lint.Rule {
                  @Suite("test display name string Tests")
                  struct `test display name string Tests` {
                    @Suite struct Unit {}
                  }
                }
                """
            #expect(`Lint.Rule Tests`.`test display name string Tests`.findings(in: dirty).count == 1)
        }
    }
#endif
