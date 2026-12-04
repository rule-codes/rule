import Lint
import Linter_Rules_Test_Support
import Testing

@testable import Linter_Rule_Rules

extension `Lint Rule Bundle rule Tests` {
    @Suite struct `Witness and deprecated` {}
}

extension `Lint Rule Bundle rule Tests`.`Witness and deprecated` {
    static func findings(
        _ id: Lint.Rule.ID,
        _ source: Swift::String,
        in bundle: [Lint.Rule.Configuration] = Lint.Rule.Bundle.rule
    ) -> Swift::Int? {
        let file = Lint.Source.parsed(from: source, file: "Sources/Witness Core/Witness.swift")
        return bundle.first { $0.rule.id == id }?.rule.observe(file, .warning).findings.count
    }

    /// A member that satisfies a requirement of a standard library protocol keeps the requirement's types; a member
    /// beside it that satisfies none is judged.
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

    /// A witness found through a conformance stated in another declaration of the type in the file.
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

    /// A nested type named for an associated type, and its own witnesses: `StringInterpolationProtocol`.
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

    /// A protocol of the package, declared in the file here, is known as the standard library's are.
    @Test func `a witness of a protocol of the package keeps its Int`() {
        let source = """
            extension Formatter { public protocol `Protocol` { associatedtype Input; func format(_ value: Input) -> String } }
            extension Radix.Formatter: Formatter::Formatter.`Protocol` {
                public func format(_ value: Int) -> String { "" }
            }
            """
        #expect(Self.findings("int public parameter", source) == 0)
    }

    /// A protocol that is neither the standard library's nor the package's is not known: its witness is judged.
    @Test func `a witness of an unknown protocol is judged`() {
        let source = "extension Radix: Other.Formatting { public func format(_ value: Int) -> String { \"\" } }"
        #expect(Self.findings("int public parameter", source) == 1)
    }

    /// A member with the requirement's name but other labels is no witness: its parameter and its result are judged.
    @Test func `other labels are no witness`() {
        let source = "public struct Bag: Collection { public func index(before i: Int) -> Int { i } }"
        #expect(Self.findings("int public parameter", source) == 2)
    }

    /// A deprecated declaration is skipped by every rule but `forwarder`, which reports it once.
    @Test func `a deprecated declaration is reported only by forwarder`() {
        let source = "@available(*, deprecated, renamed: \"read(count:)\") public func read(n: Int) {}"
        #expect(Self.findings("int public parameter", source) == 0)
        #expect(Self.findings("forwarder", source) == 1)
    }

    /// The members of a deprecated type are skipped with it.
    @Test func `the members of a deprecated type are skipped`() {
        let source = "@available(*, deprecated, message: \"use New\") public struct Old { public func read(count: Int) {} }"
        #expect(Self.findings("int public parameter", source) == 0)
    }

    /// Only `@available(*, deprecated, …)` counts: a deprecation on one platform does not.
    @Test func `a platform deprecation is judged`() {
        let source = "@available(macOS, deprecated: 13) public func read(n: Int) {}"
        #expect(Self.findings("int public parameter", source) == 1)
    }
}
