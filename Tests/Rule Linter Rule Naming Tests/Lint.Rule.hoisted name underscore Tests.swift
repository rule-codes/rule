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
        struct `hoisted name underscore Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`hoisted name underscore Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`hoisted name underscore`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`hoisted name underscore Tests`.Unit {
        @Test
        func `a hoisted type, protocol or typealias with a further underscore is flagged`() {
            let source = """
                public protocol __Magnitude_Scalar {}
                public struct __Magnitude_Representable {}
                public typealias __Buffer_Position = Int
                """
            let findings = `Lint.Rule Tests`.`hoisted name underscore Tests`.findings(in: source)
            #expect(findings.count == 3)
            #expect(findings.first?.message.contains("`__MagnitudeScalar`") == true)
        }

        @Test
        func `a hoisted name that joins its words is clean`() {
            let source = "public protocol __ArrayProtocol {}\npublic struct __BinaryCursorField {}\npublic enum __BufferPosition {}"
            #expect(`Lint.Rule Tests`.`hoisted name underscore Tests`.findings(in: source).isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`hoisted name underscore Tests`.`Edge Case` {
        @Test
        func `a name with one leading underscore, and a value, are not hoisted names`() {
            let source = "struct _Storage_Box {}\nlet __value_cache = 0\nfunc __do_it() {}"
            #expect(`Lint.Rule Tests`.`hoisted name underscore Tests`.findings(in: source).isEmpty)
        }
    }
#endif
