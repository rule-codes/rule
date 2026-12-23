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
        struct `single type per file Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`single type per file Tests` {
        static func findings(
            in source: String,
            file: String = "Sources/X/Test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`single type per file`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`single type per file Tests`.Unit {
        @Test
        func `single struct is permitted`() {
            let source = "struct Foo {}"
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single class is permitted`() {
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: "class Foo {}")
            #expect(findings.isEmpty)
        }

        @Test
        func `single enum is permitted`() {
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: "enum Foo {}")
            #expect(findings.isEmpty)
        }

        @Test
        func `single actor is permitted`() {
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: "actor Foo {}")
            #expect(findings.isEmpty)
        }

        @Test
        func `single protocol is permitted`() {
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: "protocol Foo {}")
            #expect(findings.isEmpty)
        }

        @Test
        func `two structs are flagged - second only`() {
            let source = """
                struct Foo {}
                struct Bar {}
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "single type per file")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `three top-level types flag the second and third`() {
            let source = """
                struct Foo {}
                enum Bar {}
                class Baz {}
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `mixed type kinds at file scope - second flagged`() {
            let source = """
                protocol P {}
                actor A {}
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `two types each declared in an extension are flagged - rule Nest.Name shape`() {
            let source = """
                extension Buffer {
                    public struct Linear {}
                }
                extension Buffer.Linear {
                    public struct Header {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "single type per file")
            }
        }
    }

    extension `Lint.Rule Tests`.`single type per file Tests`.`Edge Case` {
        @Test
        func `extension declarations are permitted alongside one type`() {
            let source = """
                struct Foo {
                    let x: Int
                }
                extension Foo {
                    func y() {}
                }
                extension Foo: Sendable {}
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `single type declared inside an extension is permitted`() {
            let source = """
                extension Buffer {
                    public struct Linear {}
                }
                extension Buffer.Linear: Sendable {}
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested types do NOT count as additional file-scope types`() {
            let source = """
                struct Foo {
                    struct Bar {}
                    enum Baz {
                        case a
                    }
                    class Qux {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Tests path scope-excluded - multiple types permitted`() {
            let source = """
                struct A {}
                struct B {}
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(
                in: source,
                file: "Tests/Foo Tests/Test Fixtures.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `Experiments path scope-excluded`() {
            let source = """
                enum X {}
                enum Y {}
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(
                in: source,
                file: "Experiments/Foo/main.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `Examples path scope-excluded`() {
            let source = """
                struct A {}
                struct B {}
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(
                in: source,
                file: "Examples/Demo/Main.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `type declared in an extension is a distinct file-scope type and is flagged`() {
            let source = """
                struct Foo {}
                extension Foo {
                    struct Bar {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `empty file produces no findings`() {
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: "")
            #expect(findings.isEmpty)
        }

        @Test
        func `only-extensions file produces no findings`() {
            let source = """
                extension String {
                    var doubled: String { self + self }
                }
                extension Int {
                    var twice: Int { self * 2 }
                }
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `same type declared once per #if-#else branch is NOT double-counted`() {
            let source = """
                #if os(Linux)
                struct Foo {
                    let value: Int
                }
                #else
                struct Foo {
                    let value: Int32
                }
                #endif
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a genuinely second type inside an #if branch is still flagged`() {
            let source = """
                #if os(Linux)
                struct Foo {}
                struct Bar {}
                #endif
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `function-local type is not a second file-scope type`() {
            let source = """
                struct A {}
                func f() { struct B {} }
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `two types each declared in a separate extension are still both flagged`() {
            let source = """
                extension P { struct A {} }
                extension P { struct B {} }
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `type declared inside a computed property accessor body is not a second file-scope type`() {
            let source = """
                struct A {
                    var b: Int {
                        struct Local {}
                        return 0
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `type declared inside a closure body is not a second file-scope type`() {
            let source = """
                struct A {}
                let f = {
                    struct Local {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type per file Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }
#endif
