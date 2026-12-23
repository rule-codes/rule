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
        struct `single type namespace Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`single type namespace Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`single type namespace`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`single type namespace Tests`.Unit {
        @Test
        func `caseless enum with one nested struct is flagged`() {
            let source = """
                public enum Cooperative {
                    public struct Executor {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "single type namespace")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `caseless enum with one nested class is flagged`() {
            let source = """
                enum Polling {
                    class Worker {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `caseless enum with one nested enum is flagged`() {
            let source = """
                enum Outer {
                    enum Inner {
                        case x, y
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `nested caseless namespace with one nested type is flagged too`() {
            let source = """
                enum File {
                    enum Directory {
                        struct Walk {}
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`single type namespace Tests`.`Edge Case` {
        @Test
        func `caseless enum with two nested types is NOT flagged`() {
            let source = """
                public enum File {
                    public enum Directory {
                        public struct Walk {}
                        public struct Listing {}
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `enum with cases is NOT flagged`() {
            let source = """
                enum State {
                    case foo
                    case bar
                    struct Inner {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `caseless enum with method member is NOT flagged`() {
            let source = """
                enum Util {
                    struct Inner {}
                    static func op() {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `caseless enum with only typealias and one type is flagged`() {
            let source = """
                enum Module {
                    typealias X = Int
                    struct Y {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `caseless empty enum is NOT flagged`() {
            let source = """
                enum Namespace {}
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `struct namespace with one nested type is NOT flagged`() {
            let source = """
                struct Holder {
                    struct Inner {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `caseless enum with multiple nested types is NOT flagged`() {
            let source = """
                enum File {
                    struct Path {}
                    struct Walk {}
                    enum Directory {}
                }
                """
            let findings = `Lint.Rule Tests`.`single type namespace Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }
#endif
