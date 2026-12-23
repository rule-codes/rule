#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `test file suffix Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`test file suffix Tests` {
        static let suiteSource = "@Suite struct `Fixture Tests` {}"

        static let testFunctionSource = "@Test func `fixture`() {}"

        static let helperSource = "func makeFixture() -> Int { 0 }"

        static func findings(
            source: Swift::String,
            file: Swift::String
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`test file suffix`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`test file suffix Tests`.Unit {
        @Test
        func `joined Tests suffix on a Suite file is flagged with the rename`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.suiteSource,
                file: "Tests/File Tests/FooTests.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "test file suffix")
            #expect(findings.first?.severity == .warning)
            #expect(
                findings.first?.message
                    == "[test file suffix] [TEST-009]: test file 'FooTests.swift' must "
                    + "end in ' Tests.swift'; rename to 'Foo Tests.swift'"
            )
        }

        @Test
        func `Test-only file with no suffix is flagged with an appended suffix`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.testFunctionSource,
                file: "Tests/File Tests/Behaviors.swift"
            )
            #expect(findings.count == 1)
            #expect(
                findings.first?.message
                    == "[test file suffix] [TEST-009]: test file 'Behaviors.swift' must "
                    + "end in ' Tests.swift'; rename to 'Behaviors Tests.swift'"
            )
        }

        @Test
        func `space-separated Tests suffix is permitted`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.suiteSource,
                file: "Tests/File Tests/File.Directory Tests.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `diagnostic is located at the first Suite or Test declaration`() {
            let source = """
                import Testing

                func makeFixture() -> Int { 0 }

                @Suite struct `Fixture Tests` {}
                """
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: source,
                file: "Tests/File Tests/FooTests.swift"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.location.line == 5)
            #expect(findings.first?.location.column == 1)
        }
    }

    extension `Lint.Rule Tests`.`test file suffix Tests`.`Edge Case` {
        @Test
        func `subject segment containing Tests does not fire`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.suiteSource,
                file: "Tests/File Tests/Tests.Helpers Tests.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `trailing whitespace variance is a rename not a pass`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.suiteSource,
                file: "Tests/File Tests/Foo Tests .swift"
            )
            #expect(findings.count == 1)
            #expect(
                findings.first?.message
                    == "[test file suffix] [TEST-009]: test file 'Foo Tests .swift' must "
                    + "end in ' Tests.swift'; rename to 'Foo Tests.swift'"
            )
        }

        @Test
        func `double-spaced Tests suffix remains nonconforming`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.suiteSource,
                file: "Tests/File Tests/Foo  Tests.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `dot-separated Tests suffix remains nonconforming`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.suiteSource,
                file: "Tests/File Tests/File.Directory.Tests.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `bare Tests basename renames to Tests Tests`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.suiteSource,
                file: "Tests/File Tests/Tests.swift"
            )
            #expect(findings.count == 1)
            #expect(
                findings.first?.message
                    == "[test file suffix] [TEST-009]: test file 'Tests.swift' must "
                    + "end in ' Tests.swift'; rename to 'Tests Tests.swift'"
            )
        }

        @Test
        func `relative path segment does not defeat scanning via the dot-prefix exemption`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.suiteSource,
                file: "Tests/.build/FooTests.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `nested Test functions inside a top-level type are detected`() {
            let source = """
                extension File.Tests.Unit {
                  @Test func `walks the directory`() {}
                }
                """
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: source,
                file: "Tests/File Tests/File.WalkTests.swift"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`test file suffix Tests`.Integration {
        @Test
        func `helper file with no Suite or Test declarations must not fire`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.helperSource,
                file: "Tests/Support/Fixture.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `near-miss helper file declaring one Test must fire`() {
            let source = """
                func makeFixture() -> Int { 0 }

                @Test func `fixture round-trips`() {}
                """
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: source,
                file: "Tests/Support/Fixture.swift"
            )
            #expect(findings.count == 1)
        }

        @Test
        func `non-test targets are out of scope entirely`() {
            let findings = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: `Lint.Rule Tests`.`test file suffix Tests`.suiteSource,
                file: "Sources/File/FileTests.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `self-firing control catches this suite under the legacy joined name`() {
            let path = #filePath
            let conformingName = path.split(separator: "/").last.map(Swift::String.init) ?? ""
            #expect(conformingName.hasSuffix(" Tests.swift"))
            let joinedName =
                Swift::String(conformingName.dropLast(" Tests.swift".count)) + "Tests.swift"
            let firing = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: "@Suite struct `test file suffix Tests` {}",
                file: "Tests/Rule Linter Rule Testing Tests/\(joinedName)"
            )
            let conforming = `Lint.Rule Tests`.`test file suffix Tests`.findings(
                source: "@Suite struct `test file suffix Tests` {}",
                file: "Tests/Rule Linter Rule Testing Tests/\(conformingName)"
            )
            #expect(firing.count == 1)
            #expect(conforming.isEmpty)
        }
    }
#endif
