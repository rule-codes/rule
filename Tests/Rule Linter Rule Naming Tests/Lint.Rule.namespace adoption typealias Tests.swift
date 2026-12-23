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
        struct `namespace adoption typealias Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`namespace adoption typealias Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            let rule = Lint.Rule.`namespace adoption typealias`
            return rule.observe(parsed, rule.severity.default).findings
        }
    }

    extension `Lint.Rule Tests`.`namespace adoption typealias Tests`.Unit {
        @Test
        func `same-leaf typealias is flagged for review`() {
            let source = """
                public typealias Event = Kernel.Event
                """
            let rule = Lint.Rule.`namespace adoption typealias`
            #expect(rule.severity.default == .note)
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "namespace adoption typealias")
                #expect(findings[0].severity == .note)
            }
        }

        @Test
        func `deeper same-leaf typealias is flagged`() {
            let source = """
                public typealias Channel = Kernel.IO.Channel
                """
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `pure passthrough generic typealias IS still flagged`() {
            let source = """
                extension MyNamespace {
                    public typealias Array<T> = Swift.Array<T>
                }
                """
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`namespace adoption typealias Tests`.`Edge Case` {
        @Test
        func `different-leaf typealias is NOT flagged`() {
            let source = """
                public typealias SourceLocation = Text.Location
                """
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-member-type RHS is NOT flagged`() {
            let source = """
                public typealias Foo = Int
                """
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `associatedtype satisfier in conforming extension is NOT flagged`() {
            let source = """
                extension Tagged: Collection where Underlying: Collection {
                    public typealias Index = Underlying.Index
                }
                """
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `associatedtype satisfier in conforming type body is NOT flagged`() {
            let source = """
                public struct Tagged: Collection {
                    public typealias Index = Int
                }
                """
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `same-leaf typealias in plain extension IS still flagged`() {
            let source = """
                extension Tagged {
                    public typealias Event = Kernel.Event
                }
                """
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `parameterized adoption binding the enclosing type is NOT flagged`() {
            let source = """
                extension Stack {
                    public typealias Property<Tag> =
                        Property.Property<Tag, Stack<Element>>
                }
                """
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `parameterized adoption binding a concrete type is NOT flagged`() {
            let source = """
                extension Box {
                    public typealias Property<Tag> =
                        Property.Property<Tag, Int>
                }
                """
            let findings = `Lint.Rule Tests`.`namespace adoption typealias Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }
#endif
