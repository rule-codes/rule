#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `variable named impl Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`variable named impl Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`variable named impl`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`variable named impl Tests`.Unit {
        @Test
        func `let impl is flagged`() {
            let source = "let impl = make()"
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "variable named impl")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `var impl is flagged`() {
            let source = "var impl = make()"
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `let _impl is flagged`() {
            let source = "let _impl = make()"
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `let impl with type annotation is flagged`() {
            let source = "let impl: Actor = Actor()"
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `let impl inside function body is flagged`() {
            let source = """
                func setup() {
                    let impl = factory()
                    _ = impl
                }
                """
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple impl bindings are all flagged`() {
            let source = """
                let impl = a()
                var _impl = b()
                let impl2: Int = 0
                _ = impl2
                """
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`variable named impl Tests`.`Edge Case` {
        @Test
        func `let implementation is NOT flagged`() {
            let source = "let implementation = make()"
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `let implOf is NOT flagged`() {
            let source = "let implOf = make()"
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `func parameter named impl is NOT flagged`() {
            let source = "func f(impl: Int) -> Int { impl }"
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `impl in a string literal is NOT flagged`() {
            let source = "let s = \"let impl = make()\""
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `empty file produces no findings`() {
            let findings = `Lint.Rule Tests`.`variable named impl Tests`.findings(in: "")
            #expect(findings.isEmpty)
        }
    }
#endif
