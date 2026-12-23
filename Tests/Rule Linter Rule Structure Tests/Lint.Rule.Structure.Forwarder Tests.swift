#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `forwarder Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`forwarder Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.forwarder.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`forwarder Tests`.Unit {
        @Test
        func `a declaration deprecated and renamed is flagged`() {
            let source = """
                @available(*, deprecated, renamed: "modify(_:)")
                public func withUnique() {}
                @available(*, deprecated, renamed: "Buffer.Sharing")
                public typealias Shared = Buffer.Sharing
                """
            let findings = `Lint.Rule Tests`.`forwarder Tests`.findings(in: source)
            #expect(findings.count == 2)
            #expect(findings.allSatisfy { $0.identifier == "forwarder" })
        }

        @Test
        func `a declaration deprecated with a rewrite is flagged`() {
            let source = "@available(*, deprecated, message: \"rewrite: remove(from: .front)\") public func removeFront() {}"
            #expect(`Lint.Rule Tests`.`forwarder Tests`.findings(in: source).count == 1)
        }
    }

    extension `Lint.Rule Tests`.`forwarder Tests`.`Edge Case` {
        @Test
        func `another deprecation, an unavailable name and a platform's availability are not flagged`() {
            let source = """
                @available(*, deprecated, message: "use the typed form")
                public func old() {}
                @available(*, unavailable, renamed: "new()")
                public func gone() {}
                @available(macOS 26, *)
                public func recent() {}
                """
            #expect(`Lint.Rule Tests`.`forwarder Tests`.findings(in: source).isEmpty)
        }
    }
#endif
