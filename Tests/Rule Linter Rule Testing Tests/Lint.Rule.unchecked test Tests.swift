#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `unchecked test Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`unchecked test Tests` {
        static func findings(_ source: Swift::String) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: "Tests/Fixture Tests/Fixture Tests.swift")
            return Lint.Rule.`unchecked test`.observe(parsed, .warning).findings
        }

        static func findings(inPackage source: Swift::String) throws -> [Diagnostic.Record] {
            let folder = try Lint.Source.Fixture.temporary(prefix: "unchecked-test-tests-")
            defer { Lint.Source.Fixture.remove(folder) }
            let manifest =
                "let package = Package(name: \"owner\", traits: [.trait(name: \"Parser\", enabledTraits: [\"Bytes\"]), "
                + ".trait(name: \"Bytes\"), .trait(name: \"Extra\"), .default(enabledTraits: [\"Parser\"])], "
                + "targets: [.target(name: \"Owner\"), .testTarget(name: \"Owner Tests\", dependencies: [\"Owner\"])])"
            try Lint.Source.Fixture.write(manifest, to: folder + "/owner/Package.swift")
            try Lint.Source.Fixture.write("public enum Owner {}", to: folder + "/owner/Sources/Owner/Owner.swift")
            let relative = "Tests/Owner Tests/Owner Tests.swift"
            try Lint.Source.Fixture.write(source, to: folder + "/owner/" + relative)
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(folder + "/owner/" + relative), path: Path::Path(stringLiteral: relative))
            return Lint.Rule.`unchecked test`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`unchecked test Tests`.Unit {
        @Test
        func `a test under a platform no checked build runs is a finding`() {
            let findings = `Lint.Rule Tests`.`unchecked test Tests`.findings("#if os(iOS)\n@Test func `runs`() {}\n#endif")
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "unchecked test")
            #expect(findings.first?.message.contains("`#if os(iOS)`") == true)
        }

        @Test
        func `a test under a checked platform is no finding`() {
            #expect(`Lint.Rule Tests`.`unchecked test Tests`.findings("#if os(Linux)\n@Test func `runs`() {}\n#endif").isEmpty)
            #expect(`Lint.Rule Tests`.`unchecked test Tests`.findings("#if canImport(Darwin)\n@Test func `runs`() {}\n#endif").isEmpty)
        }

        @Test
        func `a test in the else clause of a condition every checked build meets is a finding`() {
            let source = "#if os(Linux) || os(macOS) || os(Windows)\n@Test func `a`() {}\n#else\n@Test func `b`() {}\n#endif"
            let findings = `Lint.Rule Tests`.`unchecked test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`b`") == true)
        }

        @Test
        func `a test under a condition the checked builds do not fix is no finding`() {
            #expect(`Lint.Rule Tests`.`unchecked test Tests`.findings("#if FLAG\n@Test func `runs`() {}\n#endif").isEmpty)
            #expect(`Lint.Rule Tests`.`unchecked test Tests`.findings("#if canImport(Numerics)\n@Test func `runs`() {}\n#endif").isEmpty)
        }

        @Test
        func `a test disabled without its issue is a finding and one with its issue is not`() {
            #expect(`Lint.Rule Tests`.`unchecked test Tests`.findings("@Test(.disabled()) func `a`() {}").count == 1)
            #expect(`Lint.Rule Tests`.`unchecked test Tests`.findings("@Test(.enabled(if: false)) func `a`() {}").count == 1)
            #expect(
                `Lint.Rule Tests`.`unchecked test Tests`.findings(
                    "@Test(.disabled(\"slow\"), .bug(\"https://github.com/rule-codes/rule/issues/1\")) func `a`() {}"
                ).isEmpty
            )
            #expect(`Lint.Rule Tests`.`unchecked test Tests`.findings("@Test(.enabled(if: flag)) func `a`() {}").isEmpty)
            #expect(`Lint.Rule Tests`.`unchecked test Tests`.findings("@Test(.disabled(if: old, \"crash\")) func `a`() {}").isEmpty)
            #expect(
                `Lint.Rule Tests`.`unchecked test Tests`.findings("@Test(arguments: [Mode.disabled, .disabled]) func `a`(mode: Mode) {}")
                    .isEmpty
            )
        }

        @Test
        func `a disabled suite without its issue is one finding`() {
            let findings = `Lint.Rule Tests`.`unchecked test Tests`.findings(
                "@Suite(.disabled()) struct `Fixture Tests` {\n    @Test func `a`() {}\n    @Test func `b`() {}\n}"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("suite `Fixture Tests`") == true)
        }

        @Test
        func `a test behind a trait every declared build switches on is no finding`() throws {
            #expect(try `Lint.Rule Tests`.`unchecked test Tests`.findings(inPackage: "#if Extra\n@Test func `a`() {}\n#endif").isEmpty)
        }

        @Test
        func `a test behind a default trait switched off is a finding`() throws {
            let findings = try `Lint.Rule Tests`.`unchecked test Tests`.findings(inPackage: "#if !Bytes\n@Test func `a`() {}\n#endif")
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`#if !Bytes`") == true)
        }

        @Test
        func `a test behind a trait that is not a default switched off is no finding`() throws {
            #expect(try `Lint.Rule Tests`.`unchecked test Tests`.findings(inPackage: "#if !Extra\n@Test func `a`() {}\n#endif").isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`unchecked test Tests`.`Edge Case` {
        @Test
        func `an XCTest method under an Apple device platform is a finding`() {
            let source = "final class FixtureTests: XCTest" + "Case {\n#if os(watchOS)\n    func testRuns() {}\n#endif\n    func helper() {}\n}"
            let findings = `Lint.Rule Tests`.`unchecked test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`testRuns`") == true)
        }

        @Test
        func `a test outside the tests is not judged`() {
            let parsed = Lint.Source.parsed(from: "#if os(iOS)\n@Test func `a`() {}\n#endif", file: "Sources/Fixture/Fixture.swift")
            #expect(Lint.Rule.`unchecked test`.observe(parsed, .warning).findings.isEmpty)
        }
    }
#endif
