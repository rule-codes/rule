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
        struct `xctest import Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`xctest import Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`xctest import`.observe(parsed, .warning).findings
        }

        static func findingsInFork(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`xctest import in fork`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`xctest import Tests`.Unit {
        @Test
        func `bare XCTest import is flagged`() {
            let source = "import XCTest"
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "xctest import")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `XCTest submodule import is flagged`() {
            let source = "import XCTest.XCTestCase"
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `XCTest alongside other imports flags only XCTest`() {
            let source = "import Testing\nimport XCTest\nimport Foundation\n"
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public import of XCTest is flagged`() {
            let source = "public import XCTest"
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `internal import of XCTest is flagged`() {
            let source = "internal import XCTest"
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`xctest import Tests`.`Edge Case` {
        @Test
        func `Testing framework import is NOT flagged`() {
            let source = """
                import Testing
                """
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Swift stdlib imports are NOT flagged`() {
            let source = """
                import Swift
                import Synchronization
                """
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `module with XCTest in name (not the framework) is NOT flagged`() {
            let source = "import XCTestHelpers"
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `SwiftSyntaxMacrosGenericTestSupport is NOT flagged`() {
            let source = "import SwiftSyntaxMacrosGenericTestSupport"
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `empty source produces no findings`() {
            let source = ""
            let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`xctest import Tests`.Integration {
        @Test
        func `a SwiftLint disable of no_xctest_import is a finding`() {
            let disables = [
                "// swiftlint:disable no_xctest_import\nlet value = 1\n",
                "// swiftlint:disable:next no_xctest_import\nlet value = 1\n",
                "let value = 1 // swiftlint:disable:this force_try no_xctest_import\n",
                "let value = 1\n// swiftlint:disable:previous no_xctest_import\n",
            ]
            for source in disables {
                let findings = `Lint.Rule Tests`.`xctest import Tests`.findings(in: source)
                #expect(findings.map(\.identifier) == ["xctest import"], "\(source)")
            }
        }

        @Test
        func `a SwiftLint disable of another rule, or an enable, is not a finding`() {
            let sources = [
                "// swiftlint:disable:next force_try\nlet value = 1\n",
                "// swiftlint:enable no_xctest_import\nlet value = 1\n",
                "// no_xctest_import is SwiftLint's rule\nlet value = 1\n",
            ]
            for source in sources {
                #expect(`Lint.Rule Tests`.`xctest import Tests`.findings(in: source).isEmpty, "\(source)")
            }
        }

        @Test
        func `in a fork a SwiftLint disable of no_xctest_import is not a finding`() {
            let source = "// swiftlint:disable:next no_xctest_import\nlet value = 1\n"
            #expect(`Lint.Rule Tests`.`xctest import Tests`.findingsInFork(in: source).isEmpty)
            #expect(`Lint.Rule Tests`.`xctest import Tests`.findingsInFork(in: "import XCTest").count == 1)
        }
    }
#endif
