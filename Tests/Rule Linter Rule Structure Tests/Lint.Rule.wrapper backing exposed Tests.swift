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
        struct `wrapper backing exposed Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`wrapper backing exposed Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`wrapper backing exposed`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`wrapper backing exposed Tests`.Unit {
        @Test
        func `default-internal _backing in struct is flagged`() {
            let source = """
                public struct Lane {
                    let _backing: IO.Blocking.Lane
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "wrapper backing exposed")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `explicit internal _wrapped in actor is flagged`() {
            let source = """
                public actor Box {
                    internal var _wrapped: Underlying
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `package _underlying in class is flagged`() {
            let source = """
                class Wrapper {
                    package var _underlying: Storage
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`wrapper backing exposed Tests`.`Edge Case` {
        @Test
        func `private _backing is NOT flagged`() {
            let source = """
                struct Lane {
                    private let _backing: IO.Blocking.Lane
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `fileprivate _wrapped is NOT flagged`() {
            let source = """
                struct Wrapper {
                    fileprivate var _wrapped: Underlying
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `private(set) _backing is flagged`() {
            let source = """
                struct Lane {
                    private(set) var _backing: IO.Blocking.Lane
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `fileprivate(set) _wrapped is flagged`() {
            let source = """
                struct Wrapper {
                    fileprivate(set) var _wrapped: Underlying
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `usableFromInline _backing is NOT flagged`() {
            let source = """
                public struct Lane {
                    @usableFromInline
                    var _backing: IO.Blocking.Lane
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-tracked underscore name is NOT flagged`() {
            let source = """
                struct S {
                    var _other: Int
                    var _internal: String
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `_backing at file scope is NOT flagged`() {
            let source = """
                let _backing = 0
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `_backing in protocol is NOT flagged`() {
            let source = """
                protocol P {
                    var _backing: Underlying { get }
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-tracked names like backing without underscore are NOT flagged`() {
            let source = """
                struct S {
                    var backing: Underlying
                    var wrapped: Other
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `backing property declared in an extension is flagged`() {
            let source = """
                extension Lane {
                    public var _backing: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `backing property declared in an enum is flagged`() {
            let source = """
                enum Lane {
                    public static var _backing = 0
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multi-binding var with tracked name first is flagged once`() {
            let source = """
                struct Wrapper {
                    var _backing: Int = 0, other: Int = 0
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func
            `multi-binding var with tracked name second is still flagged once - break does not skip later bindings`()
        {
            let source = """
                struct Wrapper {
                    var other: Int = 0, _backing: Int = 0
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func
            `multi-binding var with two tracked names still fires once per decl - not once per binding`()
        {
            let source = """
                struct Wrapper {
                    var _backing: Int = 0, _wrapped: Int = 0
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `backing property guarded by if os is still flagged`() {
            let source = """
                struct Wrapper {
                    #if os(Linux)
                    var _backing: Int = 0
                    #endif
                }
                """
            let findings = `Lint.Rule Tests`.`wrapper backing exposed Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }
#endif
