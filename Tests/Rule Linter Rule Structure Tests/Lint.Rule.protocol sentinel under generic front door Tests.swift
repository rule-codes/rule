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
        struct `protocol sentinel under generic front door Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`protocol sentinel under generic front door Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`protocol sentinel under generic front door`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.Unit {
        @Test
        func `backtick Protocol sentinel nested under a generic front-door carrier is flagged`() {
            let source = """
                public typealias Set<Element> = __Set<Element>

                public struct __Set<Element> {}

                extension __Set where Element: Hashable {
                    public typealias `Protocol` = __SetProtocol
                }
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "protocol sentinel under generic front door")
            }
        }

        @Test
        func `bare Protocol sentinel (unescaped) is also flagged`() {
            let source = """
                public typealias Array<Element> = __Array<Element>

                public struct __Array<Element> {}

                extension __Array {
                    public typealias Protocol = __ArrayProtocol
                }
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.count == 1)
        }

        @Test
        func `Protocol sentinel nested as a struct is flagged`() {
            let source = """
                public typealias Tree<Element> = __Tree<Element>

                public struct __Tree<Element> {}

                extension __Tree {
                    public struct `Protocol` {}
                }
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.count == 1)
        }

        @Test
        func `gate declared before the sentinel extension is still resolved`() {
            let source = """
                extension __Set {
                    public typealias `Protocol` = __SetProtocol
                }

                public typealias Set<Element> = __Set<Element>
                public struct __Set<Element> {}
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.`Edge Case` {
        @Test
        func `Protocol sentinel nested on the front-door alias name itself is NOT flagged`() {
            let source = """
                public typealias Set<Element> = __Set<Element>

                extension Set {
                    public typealias `Protocol` = __SetProtocol
                }
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `non-generic typealias is NOT a front door - not flagged`() {
            let source = """
                public typealias Alias = Underlying

                extension Underlying {
                    public typealias `Protocol` = UnderlyingProtocol
                }
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.Unit {
        @Test
        func
            `bare non-generic namespace with directly-nested Protocol is NOT flagged - Store precedent`()
        {
            let source = """
                public enum Store {}

                extension Store {
                    public typealias `Protocol` = __StoreProtocol
                }
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.isEmpty)
        }

        @Test
        // swiftlint:disable:next function_name_whitespace
        func
            `generic carrier struct with no nested Protocol sentinel is NOT flagged - Storage precedent`()
        {
            let source = """
                public typealias Storage<Allocation> = __Storage<Allocation>

                public struct __Storage<Allocation> {}

                extension __Storage {
                    public struct Contiguous<Element> {}
                }
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `internal (non-public) generic typealias is NOT a front door`() {
            let source = """
                typealias Carrier<T> = __Carrier<T>

                extension __Carrier {
                    public typealias `Protocol` = __CarrierProtocol
                }
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `unrelated nested member (not Protocol) is NOT flagged`() {
            let source = """
                public typealias Set<Element> = __Set<Element>

                extension __Set {
                    public typealias Index = Int
                }
                """
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(
                in: source
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `empty file produces no findings`() {
            let findings = `Lint.Rule Tests`.`protocol sentinel under generic front door Tests`.findings(in: "")
            #expect(findings.isEmpty)
        }
    }
#endif
