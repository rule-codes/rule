#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `frozen caseless enum Tests` {}
    }

    extension `Lint.Rule Tests`.`frozen caseless enum Tests` {
        static func findings(_ source: Swift::String) -> Swift::Int {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name("Sources/X/Value.swift"))
            return Lint.Rule.`frozen caseless enum`.observe(parsed, .warning).findings.count
        }

        @Test
        func `a frozen enum without cases is reported`() {
            #expect(Self.findings("@frozen public enum Value {}") == 1)
            #expect(Self.findings("public enum Outer {\n@frozen public enum Value { struct Inner {} }\n}") == 1)
        }

        @Test
        func `a frozen enum with cases and a plain namespace are not`() {
            #expect(Self.findings("@frozen public enum Value { case ready }") == 0)
            #expect(Self.findings("@frozen public enum Value {\n#if os(Linux)\ncase ready\n#endif\n}") == 0)
            #expect(Self.findings("public enum Value {}") == 0)
        }
    }
#endif
