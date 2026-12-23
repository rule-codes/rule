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
        struct `performance suite serialized Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`performance suite serialized Tests` {
        static func findings(
            in source: String,
            file: String = "Sources/X/Test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`performance suite serialized`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`performance suite serialized Tests`.Unit {
        @Test
        func `Performance suite without serialized is flagged`() {
            let source = """
                @Suite struct Performance {}
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Performance suite with serialized is permitted`() {
            let source = """
                @Suite(.serialized) struct Performance {}
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `trait argument merely containing the substring serialized does not count`() {
            let source = """
                @Suite(.notSerialized) struct Performance {}
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Performance struct without Suite attr and without Test functions is not flagged`() {
            let source = """
                struct Performance {}
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Performance struct with a Test function but no Suite is flagged`() {
            let source = """
                struct Performance {
                    @Test func f() {}
                }
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Performance enum with a Test function but no Suite is flagged`() {
            let source = """
                enum Performance {
                    @Test static func f() {}
                }
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Performance class with a Test function but no Suite is flagged`() {
            let source = """
                class Performance {
                    @Test func f() {}
                }
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Performance actor with a Test function but no Suite is flagged`() {
            let source = """
                actor Performance {
                    @Test func f() {}
                }
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Suite on non-Performance type is not flagged`() {
            let source = """
                @Suite struct Unit {}
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Performance suite with multiple traits including serialized is permitted`() {
            let source = """
                @Suite(.tags(.benchmark), .serialized) struct Performance {}
                """
            let findings = `Lint.Rule Tests`.`performance suite serialized Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }
#endif
