#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Linter_Rule_Rules

    extension Lint.Rule.Bundle.Test.Unit {
        static func findings(
            _ id: Lint.Rule.ID,
            _ source: Swift::String,
            in bundle: [Lint.Rule.Configuration] = Lint.Rule.Bundle.rule
        ) -> Swift::Int? {
            let file = Lint.Source.parsed(from: source, file: "Sources/Witness Core/Witness.swift")
            return bundle.first { $0.rule.id == id }?.rule.observe(file, .warning).findings.count
        }

        @Test func `a witness of Collection keeps its Int`() {
            let source = """
                public struct Bag: RandomAccessCollection {
                    public var startIndex: Int { 0 }
                    public var endIndex: Int { 1 }
                    public func index(after i: Int) -> Int { i + 1 }
                    public subscript(position: Int) -> Int { position }
                    public func read(count: Int) {}
                }
                """
            #expect(Self.findings("int public parameter", source) == 1)
        }

        @Test func `a conformance in another extension makes a witness`() {
            let source = """
                public struct Bag {}
                extension Bag: Collection {}
                extension Bag {
                    public func index(after i: Int) -> Int { i + 1 }
                }
                """
            #expect(Self.findings("int public parameter", source) == 0)
        }

        @Test func `a string interpolation keeps its requirement`() {
            let source = """
                extension XML: ExpressibleByStringInterpolation {
                    public struct StringInterpolation: StringInterpolationProtocol {
                        public init(literalCapacity: Int, interpolationCount: Int) {}
                        public mutating func appendLiteral(_ literal: String) {}
                    }
                }
                """
            #expect(Self.findings("int public parameter", source) == 0)
        }

        @Test func `a witness of a protocol of the package keeps its Int`() {
            let source = """
                extension Formatter { public protocol `Protocol` { associatedtype Input; func format(_ value: Input) -> String } }
                extension Radix.Formatter: Formatter::Formatter.`Protocol` {
                    public func format(_ value: Int) -> String { "" }
                }
                """
            #expect(Self.findings("int public parameter", source) == 0)
        }

        @Test func `a witness of an unknown protocol is judged`() {
            let source = "extension Radix: Other.Formatting { public func format(_ value: Int) -> String { \"\" } }"
            #expect(Self.findings("int public parameter", source) == 1)
        }

        @Test func `other labels are no witness`() {
            let source = "public struct Bag: Collection { public func index(before i: Int) -> Int { i } }"
            #expect(Self.findings("int public parameter", source) == 2)
        }

        @Test func `a deprecated declaration is reported only by forwarder`() {
            let source = "@available(*, deprecated, renamed: \"read(count:)\") public func read(n: Int) {}"
            #expect(Self.findings("int public parameter", source) == 0)
            #expect(Self.findings("forwarder", source) == 1)
        }

        @Test func `the members of a deprecated type are skipped`() {
            let source = "@available(*, deprecated, message: \"use New\") public struct Old { public func read(count: Int) {} }"
            #expect(Self.findings("int public parameter", source) == 0)
        }

        @Test func `a platform deprecation is judged`() {
            let source = "@available(macOS, deprecated: 13) public func read(n: Int) {}"
            #expect(Self.findings("int public parameter", source) == 1)
        }
    }

    extension Lint.Rule.Bundle.Test.Unit {
        static func checkoutFindings(
            _ id: Lint.Rule.ID,
            conforming: Swift::Bool
        ) throws(Lint.Source.Fixture.Failure) -> Swift::Int? {
            let source = """
                extension Tagged\(conforming ? ": Statement" : "") {
                    public init(queryOutput: Int) {}
                }
                """
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "sql",
                    dependencies: [.package(url: "https://github.com/rule-codes/iso-9075", branch: "main")]
                )
                """,
                ".build/checkouts/iso-9075/Package.swift": "let package = Package(name: \"iso-9075\")",
                ".build/checkouts/iso-9075/Sources/ISO 9075/Statement.swift": "public protocol Statement { init(queryOutput: Int) }",
                "Sources/SQL/Tagged.swift": source,
            ])
            let parsed = fixture.parsed("Sources/SQL/Tagged.swift")
            return Lint.Rule.Bundle.rule.first { $0.rule.id == id }?.rule.observe(parsed, .warning).findings.count
        }

        @Test func `a witness of a protocol of a dependency checkout is spared by tagged extension public init`() throws {
            #expect(try Self.checkoutFindings("tagged extension public init", conforming: true) == 0)
            #expect(try Self.checkoutFindings("tagged extension public init", conforming: false) == 1)
        }
    }
#endif
