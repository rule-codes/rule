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
        struct `int public parameter Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`int public parameter Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`int public parameter`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`int public parameter Tests`.Unit {
        @Test
        func `public func with Int parameter is flagged`() {
            let source = "public func read(count: Int) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "int public parameter")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `func with no modifier of its own inside a public extension is flagged`() {
            let source = "public extension Walker { func read(count: Int) {} }"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `the FloatingPoint initializer from sign, exponent and significand is not flagged`() {
            let source = "public struct D: FloatingPoint { public init(sign: FloatingPointSign, exponent: Int, significand: D) {} }"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `an initializer with an exponent label alone is still flagged`() {
            let source = "public struct D { public init(exponent: Int) {} }"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with Int return type is flagged`() {
            let source = "public func size() -> Int { 0 }"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with Int param and Int return has two findings`() {
            let source = "public func foo(n: Int) -> Int { n }"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `public init with Int parameter is flagged`() {
            let source = """
                public struct Foo {
                    public init(count: Int) {}
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `optional Int parameter is flagged`() {
            let source = "public func read(count: Int?) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Swift-qualified Int is flagged`() {
            let source = "public func tag(value: Swift.Int) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `open func with Int return is flagged`() {
            let source = """
                public class Base {
                    open func size() -> Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `multiple public functions independently flagged`() {
            let source = """
                public func a(x: Int) {}
                public func b() -> Int { 0 }
                public func c(s: String) -> String { s }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `public subscript with Int parameter is flagged`() {
            let source = """
                public struct Cursor {
                    public subscript(offset offset: Int) -> Byte {
                        Byte(0)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public subscript with Int return type is flagged`() {
            let source = """
                public struct Counter {
                    public subscript(key: String) -> Int {
                        0
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public subscript with Int param and Int return has two findings`() {
            let source = """
                public struct Table {
                    public subscript(_ i: Int) -> Int {
                        i
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 2)
        }
    }

    extension `Lint.Rule Tests`.`int public parameter Tests`.`Edge Case` {
        @Test
        func `internal func with Int parameter is NOT flagged`() {
            let source = "func read(count: Int) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `private func with Int return is NOT flagged`() {
            let source = "private func size() -> Int { 0 }"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `package func with Int parameter is NOT flagged`() {
            let source = "package func read(count: Int) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Cardinal typed parameter is NOT flagged`() {
            let source = "public func read(count: Cardinal) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Index parameter is NOT flagged`() {
            let source = "public func at(index: Index<UInt8>) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `sized integer Int32 is NOT flagged`() {
            let source = "public func tag(fd: Int32) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `sized integer UInt8 is NOT flagged`() {
            let source = "public func encode(_ b: UInt8) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `closure with internal Int parameter is NOT flagged`() {
            let source = "public func op(_ body: (Int) -> Void) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `tuple with Int member is NOT flagged`() {
            let source = "public func tag(values: (Int, String)) {}"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `nested public function inside public type is flagged`() {
            let source = """
                public struct Buffer {
                    public func read(count: Int) {}
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `String return is NOT flagged`() {
            let source = "public func describe() -> String { \"\" }"
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `buildExpression Int return inside @resultBuilder is NOT flagged`() {
            let source = """
                @resultBuilder
                public enum Count {
                    public static func buildExpression(_ expression: Bool) -> Int {
                        expression ? 1 : 0
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `buildPartialBlock Int param inside @resultBuilder is NOT flagged`() {
            let source = """
                @resultBuilder
                public enum Count {
                    public static func buildPartialBlock(first: Int) -> Int { first }
                    public static func buildPartialBlock(accumulated: Int, next: Int) -> Int {
                        accumulated + next
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `buildExpression with Int return OUTSIDE @resultBuilder IS flagged`() {
            let source = """
                public enum NotABuilder {
                    public static func buildExpression(_ expression: String) -> Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `non-protocol Int-taking method inside @resultBuilder IS flagged`() {
            let source = """
                @resultBuilder
                public enum Builder {
                    public static func helper(_ x: Int) -> Int { x }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.count == 2)
        }

        @Test
        func `internal subscript with Int parameter is NOT flagged`() {
            let source = """
                struct Cursor {
                    subscript(offset offset: Int) -> Byte {
                        Byte(0)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `private subscript with Int return is NOT flagged`() {
            let source = """
                struct Counter {
                    private subscript(key: String) -> Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `public subscript with Cardinal parameter is NOT flagged`() {
            let source = """
                public struct Cursor {
                    public subscript(offset offset: Cardinal) -> Byte {
                        Byte(0)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`int public parameter Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }
#endif
