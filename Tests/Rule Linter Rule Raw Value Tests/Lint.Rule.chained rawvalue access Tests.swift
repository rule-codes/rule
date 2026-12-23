#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Raw_Value

    extension `Lint.Rule Tests` {
        @Suite
        struct `chained rawvalue access Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`chained rawvalue access Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`chained rawvalue access`.observe(parsed, .warning).findings
        }

        static func findings(
            in source: Swift::String,
            types: Swift::Set<Swift::String>
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, types: types)
            return Lint.Rule.`chained rawvalue access`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`chained rawvalue access Tests`.Unit {
        @Test
        func `x.rawValue.foo is flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = x.rawValue.foo"
            )
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "chained rawvalue access")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `x.rawValue.foo() is flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = x.rawValue.foo()"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `message names the real engine-recognized suppression directive`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = x.rawValue.foo"
            )
            #expect(findings.count == 1)
            if let message = findings.first?.message {
                #expect(message.contains("swift-linter:disable:next chained rawvalue access"))
                #expect(!message.contains("swiftlint:disable:next chained_rawvalue_access"))
            }
        }
    }

    extension `Lint.Rule Tests`.`chained rawvalue access Tests`.Unit {
        @Test
        func `Paren-wrapped (x.rawValue).foo is flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = (x.rawValue).foo"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `Double-paren ((x.rawValue)).foo is flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = ((x.rawValue)).foo"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `Optional-chained x-rawValue-question-mark-dot-foo is flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = x.rawValue?.foo"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `Force-unwrapped x-rawValue-bang-dot-foo is flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = x.rawValue!.foo"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `Paren-wrapped optional-chained (x-rawValue)-question-mark-dot-foo is flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = (x.rawValue)?.foo"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`chained rawvalue access Tests`.Unit {
        @Test
        func `Bare x.rawValue (terminal access) is NOT flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(in: "let n = x.rawValue")
            #expect(findings.isEmpty)
        }

        @Test
        func `x.rawValue inside string literal is NOT flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: #"let s = "x.rawValue.foo""#
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `x.foo.rawValue (rawValue at end of chain) is NOT flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = x.foo.rawValue"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `Empty file produces no findings`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(in: "")
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`chained rawvalue access Tests`.`Edge Case` {
        @Test
        func `x.rawValue in comment is NOT flagged`() {
            let source = """
                // x.rawValue.foo is the canonical anti-pattern
                let y = 42
                """
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Nested chain a.b.rawValue.c is flagged`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = a.b.rawValue.c"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `Multiple chained accesses each flagged`() {
            let source = """
                let a = x.rawValue.foo
                let b = y.rawValue.bar
                """
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `Custom severity is honored`() {
            let source = "let n = x.rawValue.foo"
            let parsed = Lint.Source.parsed(from: source)
            let findings = Lint.Rule.`chained rawvalue access`.observe(parsed, .error).findings
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].severity == .error)
            }
        }

        @Test
        func `Cardinal brand-owner run self-suppresses`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = x.rawValue.foo",
                types: ["Cardinal"]
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a non-brand-owner consumer run still fires`() {
            let findings = `Lint.Rule Tests`.`chained rawvalue access Tests`.findings(
                in: "let n = x.rawValue.foo",
                types: ["SomeConsumerType"]
            )
            #expect(findings.count == 1)
        }
    }
#endif
