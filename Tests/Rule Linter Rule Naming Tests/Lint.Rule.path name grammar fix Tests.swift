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
        struct `path name grammar fix Tests` {
            static func proposal(
                _ source: Swift::String,
                file: Swift::String,
                files: [Swift::String: Swift::String] = [:]
            ) -> Lint.Rule.Repair.Proposal {
                let control = Lint.Rule.Control(
                    id: "probe",
                    source: source,
                    path: Path::Path(stringLiteral: file),
                    expectation: .clean,
                    files: Dictionary(uniqueKeysWithValues: files.map { (Path::Path(stringLiteral: $0.key), $0.value) })
                )
                let index = control.index(tree: Parser.parse(source: source)) { Parser.parse(source: $0) }
                return Lint.Rule.`path name grammar`.repair(
                    Lint.Source.parsed(from: source, file: Lint.Source.Name(file), path: Path::Path(stringLiteral: file), index: index)
                )
            }

            static func findings(_ source: Swift::String, file: Swift::String) -> Swift::Int {
                Lint.Rule.`path name grammar`.observe(
                    Lint.Source.parsed(from: source, file: Lint.Source.Name(file), path: Path::Path(stringLiteral: file)),
                    .warning
                ).findings.count
            }
        }
    }

    extension `Lint.Rule Tests`.`path name grammar fix Tests` {
        @Test
        func `a file with a concatenated name is renamed to the path of the type it declares`() {
            let source = "extension Institute { struct Command {} }"
            #expect(Self.findings(source, file: "Sources/Institute Application/InstituteCommand.swift") == 1)
            #expect(
                Self.proposal(source, file: "Sources/Institute Application/InstituteCommand.swift")
                    == .edits([
                        .move(
                            from: "Sources/Institute Application/InstituteCommand.swift",
                            to: "Sources/Institute Application/Institute.Command.swift"
                        )
                    ])
            )
            #expect(Self.findings(source, file: "Sources/Institute Application/Institute.Command.swift") == 0)
        }

        @Test
        func `the conformance part of the name is kept`() {
            #expect(
                Self.proposal(
                    "extension Institute { struct Command {} }",
                    file: "Sources/Institute Application/InstituteCommand+Sendable.swift"
                )
                    == .edits([
                        .move(
                            from: "Sources/Institute Application/InstituteCommand+Sendable.swift",
                            to: "Sources/Institute Application/Institute.Command+Sendable.swift"
                        )
                    ])
            )
        }

        @Test
        func `a concatenated directory is left: its name is a target's`() {
            let file = "Sources/InstituteArchitectureCLI/Command.swift"
            #expect(Self.findings("struct Command {}", file: file) == 1)
            #expect(Self.proposal("struct Command {}", file: file) == .unchanged)
        }

        @Test
        func `a file is left when it declares two types, or none`() {
            let file = "Sources/Institute Application/InstituteCommand.swift"
            #expect(
                Self.proposal("extension Institute { struct Command {} }\nstruct Other {}", file: file) == .unchanged
            )
            #expect(Self.proposal("extension Institute { func run() {} }", file: file) == .unchanged)
        }

        @Test
        func `a file is left when the type's own path is concatenated`() {
            #expect(
                Self.proposal(
                    "extension InstituteArchitectureCLI { struct Command {} }",
                    file: "Sources/Institute Application/InstituteArchitectureCLICommand.swift"
                ) == .unchanged
            )
        }

        @Test
        func `a file is left when the new name is taken in its target`() {
            #expect(
                Self.proposal(
                    "extension Institute { struct Command {} }",
                    file: "Sources/Institute Application/InstituteCommand.swift",
                    files: ["Sources/Institute Application/Deep/Institute.Command.swift": "let other = 1"]
                ) == .unchanged
            )
        }
    }
#endif
