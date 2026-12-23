#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Framework

    extension `Lint.Rule Tests` {
        @Suite
        struct `xctest case Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`xctest case Tests` {
        static func findings(in source: String) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name("test.swift"))
            return Lint.Rule.`xctest case`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`xctest case Tests`.Unit {
        @Test(arguments: [
            "final class Fixture: XCTestCase {}",
            "class Fixture: XCTest.XCTestCase {}",
            "class Fixture: XCTest::XCTestCase {}",
            "class Fixture: Sendable, XCTestCase {}",
        ])
        func `a subclass of XCTestCase is flagged`(source: String) {
            #expect(`Lint.Rule Tests`.`xctest case Tests`.findings(in: source).map(\.identifier) == ["xctest case"])
        }
    }

    extension `Lint.Rule Tests`.`xctest case Tests`.`Edge Case` {
        @Test(arguments: [
            "let text = \"\"\"\n    final class Fixture: XCTestCase {}\n    \"\"\"\n",
            "// final class Fixture: XCTestCase {}\nlet value = 1\n",
            "/* final class Fixture: XCTestCase {} */\nlet value = 1\n",
            "class Fixture: XCTestCaseHelper {}",
            "class Fixture: Other.XCTestCase {}",
        ])
        func `text that only shows a subclass is not flagged`(source: String) {
            #expect(`Lint.Rule Tests`.`xctest case Tests`.findings(in: source).isEmpty)
        }
    }
#endif
