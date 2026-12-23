#if Command
    import Foundation
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `file shape fix Tests` {
            @Suite struct Unit {}
        }
    }

    extension `Lint.Rule Tests`.`file shape fix Tests` {
        static func proposal(
            _ rule: Lint.Rule,
            _ source: String,
            file: String,
            files: [String: String] = [:],
            root: String = ""
        ) -> Lint.Rule.Repair.Proposal {
            let control = Lint.Rule.Control(
                id: "probe",
                source: source,
                path: Path::Path(stringLiteral: file),
                expectation: .clean,
                files: Dictionary(uniqueKeysWithValues: files.map { (Path::Path(stringLiteral: $0.key), $0.value) })
            )
            let index = control.index(tree: Parser.parse(source: source)) { Parser.parse(source: $0) }
            let parsed = Lint.Source.parsed(
                from: source,
                file: Lint.Source.Name(root.isEmpty ? file : root + "/" + file),
                path: Path::Path(stringLiteral: file),
                index: index
            )
            return rule.repair(parsed)
        }

        static func findings(_ rule: Lint.Rule, _ source: String, file: String) -> Int {
            rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file), path: Path::Path(stringLiteral: file)), .warning)
                .findings.count
        }

        static func package(_ files: [String: String]) throws -> String {
            let root = FileManager.default.temporaryDirectory
                .appendingPathComponent("file-shape-\(UUID().uuidString)").path
            for (path, text) in files {
                let url = URL(fileURLWithPath: root + "/" + path)
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try Data(text.utf8).write(to: url)
            }
            return root
        }
    }

    extension `Lint.Rule Tests`.`file shape fix Tests`.Unit {
        @Test(arguments: [
            "final class Runs {}\nlet runs = Runs()",
            "extension Runs { var value: Int { 0 } }\nawait report()",
        ])
        func `main swift with top-level code of an executable target keeps its name`(source: String) throws {
            let file = "Sources/Tool/main.swift"
            let root = try `Lint.Rule Tests`.`file shape fix Tests`.package([
                "Package.swift": #"let package = Package(name: "tool", targets: [.executableTarget(name: "Tool")])"#,
                file: source,
            ])
            defer { try? FileManager.default.removeItem(atPath: root) }
            for rule in [Lint.Rule.`file name nested path`, .`extension file naming`] {
                let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(rule, source, file: file, root: root)
                #expect(proposal == .unchanged)
                let parsed = Lint.Source.parsed(
                    from: source,
                    file: Lint.Source.Name(root + "/" + file),
                    path: Path::Path(stringLiteral: file)
                )
                #expect(rule.observe(parsed, .warning).findings.isEmpty)
            }
        }

        @Test(arguments: [
            ("executableTarget", "final class Runs {}"),
            ("target", "final class Runs {}\nlet runs = Runs()"),
        ])
        func `main swift without top-level code or in a library target is renamed as before`(
            factory: String,
            source: String
        ) throws {
            let file = "Sources/Tool/main.swift"
            let root = try `Lint.Rule Tests`.`file shape fix Tests`.package([
                "Package.swift": "let package = Package(name: \"tool\", targets: [.\(factory)(name: \"Tool\")])",
                file: source,
            ])
            defer { try? FileManager.default.removeItem(atPath: root) }
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`file name nested path`,
                source,
                file: file,
                root: root
            )
            #expect(proposal == .edits([.move(from: "Sources/Tool/main.swift", to: "Sources/Tool/Runs.swift")]))
        }

        @Test
        func `a file is renamed to the dotted path of the type it declares`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`file name nested path`,
                "extension Array { public struct Iterator {} }",
                file: "Sources/X/Wrong.swift"
            )
            #expect(proposal == .edits([.move(from: "Sources/X/Wrong.swift", to: "Sources/X/Array.Iterator.swift")]))
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.findings(
                    .`file name nested path`,
                    "extension Array { public struct Iterator {} }",
                    file: "Sources/X/Array.Iterator.swift"
                ) == 0
            )
        }

        @Test
        func `a file is left when the name is taken in its target`() {
            let source = "extension Array { public struct Iterator {} }"
            let taken = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`file name nested path`,
                source,
                file: "Sources/X/Wrong.swift",
                files: ["Sources/X/Deep/Array.Iterator.swift": "let other = 1"]
            )
            #expect(taken == .unchanged)
            let folded = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`file name nested path`,
                source,
                file: "Sources/X/Wrong.swift",
                files: ["Sources/X/array.iterator.swift": "let other = 1"]
            )
            #expect(folded == .unchanged)
        }

        @Test
        func `a file of another target with the same name does not stop the rename`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`file name nested path`,
                "extension Array { public struct Iterator {} }",
                file: "Sources/X/Wrong.swift",
                files: ["Sources/Y/Array.Iterator.swift": "let other = 1"]
            )
            #expect(proposal == .edits([.move(from: "Sources/X/Wrong.swift", to: "Sources/X/Array.Iterator.swift")]))
        }

        @Test
        func `a file is not named for a suite that a sentence names`() {
            let source = "struct `Channels keep delivery under load` {}"
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.findings(
                    .`file name nested path`,
                    source,
                    file: "Sources/X/Channel.swift"
                ) == 1
            )
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                    .`file name nested path`,
                    source,
                    file: "Sources/X/Channel.swift"
                ) == .unchanged
            )
            #expect(structurePathNamesFile("Foo.Bar"))
            #expect(structurePathNamesFile("Foo.Bar Tests"))
            #expect(!structurePathNamesFile("Foo bar.Baz"))
            #expect(!structurePathNamesFile(" Tests"))
        }

        @Test
        func `a file with a lawful name gets no proposal`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`file name nested path`,
                "public struct Iterator {}",
                file: "Sources/X/Iterator.swift"
            )
            #expect(proposal == .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`file shape fix Tests`.Unit {
        @Test
        func `a file of conformance extensions is renamed Base+Conformance`() {
            let source = "extension Foo: Equatable2 {}\n"
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.findings(
                    .`extension file naming`,
                    source,
                    file: "Sources/X/FooEquality.swift"
                ) == 1
            )
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                source,
                file: "Sources/X/FooEquality.swift"
            )
            #expect(proposal == .edits([.move(from: "Sources/X/FooEquality.swift", to: "Sources/X/Foo+Equatable2.swift")]))
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.findings(
                    .`extension file naming`,
                    source,
                    file: "Sources/X/Foo+Equatable2.swift"
                ) == 0
            )
        }

        @Test
        func `a file of member extensions is renamed to its base when the target has no such file`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                "extension Foo {\n    func helper() {}\n}\n",
                file: "Sources/X/FooHelpers.swift"
            )
            #expect(proposal == .edits([.move(from: "Sources/X/FooHelpers.swift", to: "Sources/X/Foo.swift")]))
        }

        @Test(.timeLimit(.minutes(1)))
        func `a file of member extensions goes into the file of its base, with the imports that file lacks`() throws {
            let home = "import A\n\npublic struct Foo {}\n"
            let source = "import A\nimport B\n\nextension Foo {\n    func helper() {}\n}\n"
            let root = try `Lint.Rule Tests`.`file shape fix Tests`.package([
                "Sources/X/Foo.swift": home,
                "Sources/X/FooHelpers.swift": source,
            ])
            defer { try? FileManager.default.removeItem(atPath: root) }
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                source,
                file: "Sources/X/FooHelpers.swift",
                files: ["Sources/X/Foo.swift": home],
                root: root
            )
            #expect(
                proposal
                    == .edits([
                        .rewrite(
                            path: "Sources/X/Foo.swift",
                            contents:
                                "import A\nimport B\n\npublic struct Foo {}\n\nextension Foo {\n    func helper() {}\n}\n"
                        ),
                        .delete(path: "Sources/X/FooHelpers.swift"),
                    ])
            )
        }

        @Test(.timeLimit(.minutes(1)))
        func `extensions under a compiler condition go into the file of the base with their condition`() throws {
            let home = "public struct Foo {}\n"
            let source = "#if !hasFeature(Embedded)\n    extension Foo {\n        func helper() {}\n    }\n#endif\n"
            let root = try `Lint.Rule Tests`.`file shape fix Tests`.package([
                "Sources/X/Foo.swift": home,
                "Sources/X/FooHelpers.swift": source,
            ])
            defer { try? FileManager.default.removeItem(atPath: root) }
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                source,
                file: "Sources/X/FooHelpers.swift",
                files: ["Sources/X/Foo.swift": home],
                root: root
            )
            #expect(
                proposal
                    == .edits([
                        .rewrite(path: "Sources/X/Foo.swift", contents: home + "\n" + source),
                        .delete(path: "Sources/X/FooHelpers.swift"),
                    ])
            )
        }

        @Test(.timeLimit(.minutes(1)))
        func `a merge is not proposed when both files declare one private name`() throws {
            let home = "public struct Foo {}\n\nprivate func helper() {}\n"
            let source = "extension Foo {\n    fileprivate func helper() {}\n}\n"
            let root = try `Lint.Rule Tests`.`file shape fix Tests`.package([
                "Sources/X/Foo.swift": home,
                "Sources/X/FooHelpers.swift": source,
            ])
            defer { try? FileManager.default.removeItem(atPath: root) }
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                source,
                file: "Sources/X/FooHelpers.swift",
                files: ["Sources/X/Foo.swift": home],
                root: root
            )
            #expect(proposal == .unchanged)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a merge is not proposed when a condition holds anything but extensions`() throws {
            let home = "public struct Foo {}\n"
            let source = "#if os(Linux)\n    extension Foo {}\n    func free() {}\n#endif\n\nextension Foo {\n    func helper() {}\n}\n"
            let root = try `Lint.Rule Tests`.`file shape fix Tests`.package([
                "Sources/X/Foo.swift": home,
                "Sources/X/FooHelpers.swift": source,
            ])
            defer { try? FileManager.default.removeItem(atPath: root) }
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                source,
                file: "Sources/X/FooHelpers.swift",
                files: ["Sources/X/Foo.swift": home],
                root: root
            )
            #expect(proposal == .unchanged)
        }

        @Test
        func `a merge is not proposed when the file of the base cannot be read`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                "extension Foo {\n    func helper() {}\n}\n",
                file: "Sources/X/FooHelpers.swift",
                files: ["Sources/X/Foo.swift": "public struct Foo {}\n"],
                root: "/nowhere/at/all"
            )
            #expect(proposal == .unchanged)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a merge is not proposed when the two files import one module in two ways`() throws {
            let home = "public import A\n\npublic struct Foo {}\n"
            let source = "internal import A\n\nextension Foo {\n    func helper() {}\n}\n"
            let root = try `Lint.Rule Tests`.`file shape fix Tests`.package([
                "Sources/X/Foo.swift": home,
                "Sources/X/FooHelpers.swift": source,
            ])
            defer { try? FileManager.default.removeItem(atPath: root) }
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                source,
                file: "Sources/X/FooHelpers.swift",
                files: ["Sources/X/Foo.swift": home],
                root: root
            )
            #expect(proposal == .unchanged)
        }

        @Test
        func `a file whose name needs a discriminator is named after its where clause`() {
            let source = "extension Tagged where Tag == Radian {\n    func normalized() {}\n}\n"
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.findings(
                    .`extension file naming`,
                    source,
                    file: "Sources/X/Radian+Normalization.swift"
                ) == 1
            )
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                source,
                file: "Sources/X/Radian+Normalization.swift"
            )
            #expect(
                proposal
                    == .edits([
                        .move(from: "Sources/X/Radian+Normalization.swift", to: "Sources/X/Tagged where Tag is Radian.swift")
                    ])
            )
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.findings(
                    .`extension file naming`,
                    source,
                    file: "Sources/X/Tagged where Tag is Radian.swift"
                ) == 0
            )
        }

        @Test
        func `a discriminator is not made from where clauses that differ, or from text no file name can hold`() {
            let sources = [
                "extension Foo where T == A {\n    func a() {}\n}\n\nextension Foo where T == B {\n    func b() {}\n}\n",
                "extension Foo where T == A {\n    func a() {}\n}\n\nextension Foo {\n    func b() {}\n}\n",
                "extension Foo where T == Array<Int> {\n    func a() {}\n}\n",
            ]
            for source in sources {
                let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                    .`extension file naming`,
                    source,
                    file: "Sources/X/FooHelpers.swift"
                )
                #expect(proposal == .unchanged, "\(source)")
            }
        }

        @Test
        func `a file that extends two bases is left: how to split it is an author's choice`() {
            let source = "extension Foo {\n    func a() {}\n}\n\nextension Bar {\n    func b() {}\n}\n"
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.findings(
                    .`extension file naming`,
                    source,
                    file: "Sources/X/Helpers.swift"
                ) > 0
            )
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`extension file naming`,
                source,
                file: "Sources/X/Helpers.swift"
            )
            #expect(proposal == .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`file shape fix Tests`.Unit {
        @Test
        func `each type but the file's own goes to a file of its own, with the imports and its extensions`() {
            let source = """
                import A

                public struct Foo {}

                public struct Bar {}

                extension Bar {
                    func helper() {}
                }

                extension Foo {
                    func other() {}
                }

                """
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.findings(
                    .`single type per file`,
                    source,
                    file: "Sources/X/Foo.swift"
                ) > 0
            )
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                source,
                file: "Sources/X/Foo.swift"
            )
            let kept = "import A\n\npublic struct Foo {}\n\nextension Foo {\n    func other() {}\n}\n"
            let made = "import A\n\npublic struct Bar {}\n\nextension Bar {\n    func helper() {}\n}\n"
            #expect(
                proposal
                    == .edits([
                        .rewrite(path: "Sources/X/Foo.swift", contents: kept),
                        .create(path: "Sources/X/Bar.swift", contents: made),
                    ])
            )
            for (text, file) in [(kept, "Sources/X/Foo.swift"), (made, "Sources/X/Bar.swift")] {
                #expect(!Parser.parse(source: text).hasError)
                #expect(
                    `Lint.Rule Tests`.`file shape fix Tests`.findings(.`single type per file`, text, file: file) == 0
                )
            }
        }

        @Test
        func `a type nested by an extension goes to a file named for its path`() {
            let source = "public enum Foo {}\n\nextension Foo {\n    public struct Bar {}\n}\n"
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                source,
                file: "Sources/X/Foo.swift"
            )
            #expect(
                proposal
                    == .edits([
                        .rewrite(path: "Sources/X/Foo.swift", contents: "public enum Foo {}\n"),
                        .create(
                            path: "Sources/X/Foo.Bar.swift",
                            contents: "extension Foo {\n    public struct Bar {}\n}\n"
                        ),
                    ])
            )
        }

        @Test
        func `a file with a fileprivate declaration is left`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                "struct Foo {}\n\nstruct Bar {}\n\nfileprivate func shared() {}\n",
                file: "Sources/X/Foo.swift"
            )
            #expect(proposal == .unchanged)
        }

        @Test
        func `a file with a private declaration at file scope is left`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                "struct Foo {}\n\nstruct Bar {}\n\nprivate let shared = 1\n",
                file: "Sources/X/Foo.swift"
            )
            #expect(proposal == .unchanged)
        }

        @Test
        func `a file with a type under a compiler condition is left`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                "struct Foo {}\n\n#if os(Linux)\nstruct Bar {}\n#endif\n\nstruct Baz {}\n",
                file: "Sources/X/Foo.swift"
            )
            #expect(proposal == .unchanged)
        }

        @Test
        func `a file is left when a new file's name is taken`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                "struct Foo {}\n\nstruct Bar {}\n",
                file: "Sources/X/Foo.swift",
                files: ["Sources/X/Bar.swift": "let other = 1"]
            )
            #expect(proposal == .unchanged)
        }

        @Test
        func `an extension that declares types next to other members is taken apart`() {
            let source = """
                extension Async {
                    public final class Barrier {}
                }

                extension Async.Barrier {
                    typealias Outcome = Int

                    struct Entry {
                        let outcome: Outcome
                    }

                    struct State {}
                }

                """
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                source,
                file: "Sources/X/Async.Barrier.swift"
            )
            let kept = """
                extension Async {
                    public final class Barrier {}
                }

                extension Async.Barrier {
                    typealias Outcome = Int
                }

                """
            let entry = """
                extension Async.Barrier {

                    struct Entry {
                        let outcome: Outcome
                    }
                }

                """
            let state = """
                extension Async.Barrier {

                    struct State {}
                }

                """
            #expect(
                proposal
                    == .edits([
                        .rewrite(path: "Sources/X/Async.Barrier.swift", contents: kept),
                        .create(path: "Sources/X/Async.Barrier.Entry.swift", contents: entry),
                        .create(path: "Sources/X/Async.Barrier.State.swift", contents: state),
                    ])
            )
            for text in [kept, entry, state] { #expect(!Parser.parse(source: text).hasError) }
        }

        @Test
        func `an extension taken apart declares its conformance once`() {
            let source = """
                public struct Foo {}

                extension Foo: Equatable {
                    public static func == (a: Foo, b: Foo) -> Bool { true }

                    struct State {}
                }

                """
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                source,
                file: "Sources/X/Foo.swift"
            )
            let kept = """
                public struct Foo {}

                extension Foo: Equatable {
                    public static func == (a: Foo, b: Foo) -> Bool { true }
                }

                """
            let state = """
                extension Foo {

                    struct State {}
                }

                """
            #expect(
                proposal
                    == .edits([
                        .rewrite(path: "Sources/X/Foo.swift", contents: kept),
                        .create(path: "Sources/X/Foo.State.swift", contents: state),
                    ])
            )
        }

        @Test
        func `a nested type that names a private member of its outer type stays with it`() {
            let named = """
                public struct Foo {
                    private static let limit = 1
                }

                extension Foo {
                    struct Bar {
                        let value = Foo.limit
                    }
                }

                """
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                    .`single type per file`,
                    named,
                    file: "Sources/X/Foo.swift"
                ) == .unchanged
            )
            let initializer = """
                public struct Foo {
                    private init() {}
                }

                extension Foo {
                    struct Bar {
                        let value = Foo()
                    }
                }

                """
            #expect(
                `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                    .`single type per file`,
                    initializer,
                    file: "Sources/X/Foo.swift"
                ) == .unchanged
            )
        }

        @Test
        func `a nested type that names no private member of its outer type goes to its own file`() {
            let source = """
                public struct Foo {
                    private let limit = 1
                }

                extension Foo {
                    struct Bar {}
                }

                """
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                source,
                file: "Sources/X/Foo.swift"
            )
            #expect(
                proposal
                    == .edits([
                        .rewrite(
                            path: "Sources/X/Foo.swift",
                            contents: "public struct Foo {\n    private let limit = 1\n}\n"
                        ),
                        .create(path: "Sources/X/Foo.Bar.swift", contents: "extension Foo {\n    struct Bar {}\n}\n"),
                    ])
            )
        }

        @Test
        func `a file that is one compiler-condition block is split inside it, and each file states the condition`() {
            let source = """
                #if !hasFeature(Embedded)

                    import A

                    struct Foo {}

                    struct Bar {}
                #endif

                """
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                source,
                file: "Sources/X/Foo.swift"
            )
            #expect(
                proposal
                    == .edits([
                        .rewrite(
                            path: "Sources/X/Foo.swift",
                            contents: "#if !hasFeature(Embedded)\n\n    import A\n\n    struct Foo {}\n#endif\n"
                        ),
                        .create(
                            path: "Sources/X/Bar.swift",
                            contents: "#if !hasFeature(Embedded)\nimport A\n\n    struct Bar {}\n#endif\n"
                        ),
                    ])
            )
        }

        @Test
        func `a new file imports without public, and a type that other modules see stays with a public import`() {
            let source = """
                public import A
                @_exported public import B
                import C

                public struct Foo {}

                struct Hidden {}

                public struct Shown {}

                """
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                source,
                file: "Sources/X/Foo.swift"
            )
            #expect(
                proposal
                    == .edits([
                        .rewrite(
                            path: "Sources/X/Foo.swift",
                            contents:
                                "public import A\n@_exported public import B\nimport C\n\npublic struct Foo {}\n\npublic struct Shown {}\n"
                        ),
                        .create(path: "Sources/X/Hidden.swift", contents: "import A\nimport C\n\nstruct Hidden {}\n"),
                    ])
            )
        }

        @Test
        func `a file whose other types all show something keeps them when it has a public import`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                "public import A\n\npublic struct Foo {}\n\n@usableFromInline struct Bar {}\n",
                file: "Sources/X/Foo.swift"
            )
            #expect(proposal == .unchanged)
        }

        @Test
        func `public types go to their own files when no import has an access level`() {
            let proposal = `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                .`single type per file`,
                "import A\n\npublic struct Foo {}\n\npublic struct Bar {}\n",
                file: "Sources/X/Foo.swift"
            )
            #expect(
                proposal
                    == .edits([
                        .rewrite(path: "Sources/X/Foo.swift", contents: "import A\n\npublic struct Foo {}\n"),
                        .create(path: "Sources/X/Bar.swift", contents: "import A\n\npublic struct Bar {}\n"),
                    ])
            )
        }
    }
#endif
