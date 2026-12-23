#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Framework

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `suite categories Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`suite categories Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`suite categories`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`suite categories Tests`.Unit {
        @Test
        func `canonical three-category structure passes`() {
            let source = """
                @Suite
                struct `Foo Buffer Tests` {
                    @Suite struct Unit {}
                    @Suite struct `Edge Case` {}
                    @Suite struct Integration {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `four-category structure (legacy with Performance extra) still passes`() {
            let source = """
                @Suite
                struct `Foo Buffer Tests` {
                    @Suite struct Unit {}
                    @Suite struct `Edge Case` {}
                    @Suite struct Integration {}
                    @Suite(.serialized) struct Performance {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `legacy flat shape with no categories is flagged`() {
            let source = """
                @Suite
                struct `Foo Buffer Tests` {
                    @Test func basic() {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "suite categories")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `Performance omitted is permitted (no longer required)`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                    @Suite struct `Edge Case` {}
                    @Suite struct Integration {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `partial conformance missing two categories is flagged`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                    @Suite struct `Edge Case` {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `qualified @Testing.Suite spelling with missing categories is flagged`() {
            let source = """
                @Testing.Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("Edge Case"))
                #expect(findings[0].message.contains("Integration"))
            }
        }

        @Test
        func `qualified @Testing.Suite spelling on category structs counts as declared`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                    @Testing.Suite struct Unit {}
                    @Testing.Suite struct `Edge Case` {}
                    @Testing.Suite struct Integration {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `top-level @Suite enum (not struct) is not the rule's target`() {
            let source = """
                @Suite
                enum FooTests {
                    @Test func basic() {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`suite categories Tests`.`Edge Case` {
        @Test
        func `extension-form file (no top-level @Suite struct) is not flagged`() {
            let source = """
                import Testing

                extension Foo.Test.Unit {
                    @Test func basic() {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested @Suite struct (not top-level) is not flagged`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                    @Suite struct `Edge Case` {}
                    @Suite struct Integration {}
                    @Suite(.serialized) struct Performance {}
                }

                extension `Foo Tests`.Unit {
                    @Test func basic() {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `struct without @Suite attribute is not flagged`() {
            let source = """
                struct PlainStruct {
                    let value: Int
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `@Suite(.serialized) trait variant counts as @Suite`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                    @Suite(.serialized) struct `Edge Case` {}
                    @Suite struct Integration {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `empty source produces no findings`() {
            let source = ""
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `house suite idiom - extension-declared suite missing categories is flagged`() {
            let source = """
                extension Lint.Rule {
                    @Suite
                    struct `Foo Tests` {
                        @Suite struct Unit {}
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("Edge Case"))
                #expect(findings[0].message.contains("Integration"))
            }
        }

        @Test
        func `house suite idiom - extension-declared suite with all three categories passes`() {
            let source = """
                extension Lint.Rule {
                    @Suite
                    struct `Foo Tests` {
                        @Suite struct Unit {}
                        @Suite struct `Edge Case` {}
                        @Suite struct Integration {}
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `near-miss attribute name that merely ends in Suite (no separating dot) is excluded`() {
            let source = """
                @BarSuite
                struct `Foo Tests` {
                    @Suite struct Unit {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `near-miss category attribute that merely ends in Suite does not count as declared`() {
            let source = """
                @Suite
                struct `Foo Tests` {
                    @BarSuite struct Unit {}
                    @Suite struct `Edge Case` {}
                    @Suite struct Integration {}
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].message.contains("Unit"))
            }
        }

        @Test
        func `suite declared inside a non-extension nominal type stays out of scope`() {
            let source = """
                struct Namespace {
                    @Suite
                    struct `Foo Tests` {
                        @Suite struct Unit {}
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`suite categories Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }
#endif
