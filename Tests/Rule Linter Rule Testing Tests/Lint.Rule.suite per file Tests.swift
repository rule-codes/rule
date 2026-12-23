#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Testing
    import Testing

    @Suite struct `Lint.Rule.suite per file Tests` {
        static let source = "public struct Stack {}"

        static func edits(_ files: [Swift::String: Swift::String], at path: Swift::String) throws -> Lint.Rule.Repair.Proposal {
            let fixture = try Lint.Source.Fixture(files: files)
            defer { withExtendedLifetime(fixture) {} }
            var index = Lint.Source.Index()
            for path in files.keys { index.imports[Path::Path(stringLiteral: path)] = [] }
            let parsed = fixture.parsed(path)
            return Lint.Rule.`suite per file`.repair(
                Lint.Source.Parsed(file: parsed.file, path: parsed.path, tree: parsed.tree, converter: parsed.converter, index: index)
            )
        }

        @Test func `category suites go up into the one suite, and references follow`() throws {
            let path = "Tests/Fixture Tests/Stack Tests.swift"
            let old = """
                import Testing

                enum `Stack Tests` {}

                extension `Stack Tests` {
                    @Suite struct Test {
                        @Suite struct Unit {}
                    }
                }

                extension `Stack Tests`.Test {
                    static func made() -> Stack { Stack() }
                }

                extension `Stack Tests`.Test.Unit {
                    @Test
                    func `empty`() {
                        #expect(`Stack Tests`.Test.made().count == 0)
                    }
                }

                private struct Log {}

                """
            let new = """
                import Testing

                @Suite struct `Stack Tests` {
                    static func made() -> Stack { Stack() }
                    @Test
                    func `empty`() {
                        #expect(`Stack Tests`.made().count == 0)
                    }
                }

                private struct Log {}

                """
            let proposal = try Self.edits([path: old, "Sources/Fixture/Stack.swift": Self.source], at: path)
            #expect(proposal == .edits([.rewrite(path: Path::Path(stringLiteral: path), contents: new)]))
        }

        @Test func `a file named for a topic takes the name and folder of the source its suite names`() throws {
            let path = "Tests/Fixture Tests/Topic Tests.swift"
            let old = "extension Stack {\n    @Suite struct Test {\n        @Test func `a`() { #expect(Stack().count == 0) }\n    }\n}\n"
            let new = "@Suite struct `Stack Tests` {\n        @Test func `a`() { #expect(Stack().count == 0) }\n}\n"
            let proposal = try Self.edits([path: old, "Sources/Fixture/Values/Stack.swift": Self.source], at: path)
            #expect(
                proposal
                    == .edits([
                        .rewrite(path: Path::Path(stringLiteral: path), contents: new),
                        .move(from: Path::Path(stringLiteral: path), to: "Tests/Fixture Tests/Values/Stack Tests.swift"),
                    ])
            )
        }

        @Test(arguments: [
            "@Suite struct Test { @Suite struct Unit { @Test func `a`() {} }; @Suite struct More { @Test func `a`() {} } }",
            "@Suite struct Test { @Suite struct Unit { let value = 1; @Test func `a`() {} }; @Test func `b`() {} }",
            "@Suite struct Test { @Suite(.serialized) struct Unit { @Test func `a`() {} }; @Test func `b`() {} }",
            "extension `Other Tests` { @Test func `a`() {} }",
            "#if os(Linux)\n@Suite struct Test { @Test func `a`() {} }\n#endif",
        ])
        func `a merge that would change what a test does is left to a person`(old: Swift::String) throws {
            let path = "Tests/Fixture Tests/Stack Tests.swift"
            #expect(try Self.edits([path: old, "Sources/Fixture/Stack.swift": Self.source], at: path) == .unchanged)
        }

        @Test func `a suite that another file extends stays`() throws {
            let path = "Tests/Fixture Tests/Stack Tests.swift"
            let files = [
                path: "@Suite struct `Old Tests` { @Test func `a`() {} }",
                "Tests/Fixture Tests/More Tests.swift": "extension `Old Tests` { @Test func `b`() {} }",
                "Sources/Fixture/Stack.swift": Self.source,
            ]
            #expect(try Self.edits(files, at: path) == .unchanged)
        }

        @Test(arguments: [
            ("@MainActor\n@Suite", "@MainActor\n@Suite"), ("@Suite", "@Suite"), ("@MainActor\n@Suite(.serialized)", nil),
        ])
        func `an enclosing suite of another file gives its actor, and its traits stop the merge`(
            host: Swift::String,
            attributes: Swift::String?
        ) throws {
            let path = "Tests/Fixture Tests/Stack Tests.swift"
            let files = [
                path: "extension `Snapshot Tests` {\n    @Suite struct Shape {\n    @Test func `a`() {}\n    }\n}\n",
                "Tests/Fixture Tests/Snapshot Tests.swift": host + "\nstruct `Snapshot Tests` {}\n",
                "Sources/Fixture/Stack.swift": Self.source,
            ]
            let expected = attributes.map { attributes in
                Lint.Rule.Repair.Proposal.edits([
                    .rewrite(path: Path::Path(stringLiteral: path), contents: attributes + " struct `Stack Tests` {\n    @Test func `a`() {}\n}\n")
                ])
            }
            #expect(try Self.edits(files, at: path) == expected ?? .unchanged)
        }
    }
#endif
