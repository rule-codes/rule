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
        struct `redundant prefix Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`redundant prefix Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`redundant prefix`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`redundant prefix Tests`.Unit {
        @Test
        func `Walk-WalkOptions inside Walk is flagged`() {
            let source = """
                enum Walk {
                    struct WalkOptions {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "redundant prefix")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `File-FileError inside File is flagged`() {
            let source = """
                enum File {
                    enum FileError {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `extension Manifest with ManifestEntry is flagged`() {
            let source = """
                extension Manifest {
                    struct ManifestEntry {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `nested extension on member type uses last component`() {
            let source = """
                extension A.B.C {
                    struct CFoo {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `class hierarchy Foo-FooBar is flagged`() {
            let source = """
                class Foo {
                    class FooBar {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `actor Service-ServiceState is flagged`() {
            let source = """
                actor Service {
                    struct ServiceState {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple offending nested types are all flagged`() {
            let source = """
                enum Walk {
                    struct WalkOptions {}
                    struct WalkResult {}
                    enum WalkError {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.count == 3)
        }
    }

    extension `Lint.Rule Tests`.`redundant prefix Tests`.`Edge Case` {
        @Test
        func `bare Options inside Walk is NOT flagged`() {
            let source = """
                enum Walk {
                    struct Options {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `top-level Walk has no enclosing - NOT flagged`() {
            let source = "enum Walk {}"
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `top-level WalkOptions outside Walk is NOT flagged`() {
            let source = "struct WalkOptions {}"
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `unrelated nested name Bar inside Walk is NOT flagged`() {
            let source = """
                enum Walk {
                    struct Bar {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `prefix-substring without uppercase boundary is NOT flagged`() {
            let source = """
                enum Foo {
                    struct Foobar {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `same-name nested type Foo inside Foo is NOT flagged`() {
            let source = """
                enum Foo {
                    struct Foo {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `triple nesting with redundancy at innermost is flagged`() {
            let source = """
                enum Outer {
                    enum Walk {
                        struct WalkOptions {}
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `sugar-typed extension (array) has no enclosing name - NOT flagged`() {
            let source = """
                extension [Byte] {
                    struct View {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `sugar-typed extension (optional) has no enclosing name - NOT flagged`() {
            let source = """
                extension Byte? {
                    struct View {}
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `triple nesting with redundancy at middle level is flagged`() {
            let source = """
                enum File {
                    enum FileSystem {
                        struct X {}
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`redundant prefix Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }
#endif
