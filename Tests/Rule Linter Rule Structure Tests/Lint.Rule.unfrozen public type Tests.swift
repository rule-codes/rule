import Lint
import Linter_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_Structure

extension `Lint.Rule Tests` {
    @Suite
    struct `unfrozen public type Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }
}

extension `Lint.Rule Tests`.`unfrozen public type Tests` {
    static func findings(_ source: Swift::String, file: Swift::String = "Sources/X/X.swift") -> [Diagnostic.Record] {
        Lint.Rule.`unfrozen public type`.observe(Lint.Source.parsed(from: source, file: file), .warning).findings
    }

    static func repaired(_ source: Swift::String) -> Swift::String? {
        let proposal = Lint.Rule.`unfrozen public type`.repair(Lint.Source.parsed(from: source, file: "Sources/X/X.swift"))
        guard case .edits(let edits) = proposal, case .rewrite(_, let contents) = edits.first else { return nil }
        return contents
    }
}

extension `Lint.Rule Tests`.`unfrozen public type Tests`.Unit {
    @Test
    func `public structs and enums without frozen are flagged`() {
        let findings = `Lint.Rule Tests`.`unfrozen public type Tests`.findings(
            """
            public struct Value {}
            public enum Shape { public struct Corner {} }
            public extension Shape { enum Side { case left } }
            extension Value { public struct Part {} }
            """
        )
        #expect(findings.count == 5)
        #expect(findings[0].message.hasPrefix("[unfrozen public type]:"))
    }

    @Test
    func `frozen, hidden, class and test types are not flagged`() {
        let findings = `Lint.Rule Tests`.`unfrozen public type Tests`.findings(
            """
            @frozen public struct Value {}
            @_fixed_layout public struct Legacy {}
            struct Hidden { public struct Inner {} }
            @usableFromInline internal struct Storage {}
            package enum Shared {}
            public final class Box { struct Inner {} }
            public func make() { struct Local {} }
            """
        )
        #expect(findings.isEmpty)
        #expect(
            `Lint.Rule Tests`.`unfrozen public type Tests`.findings(
                "public struct Fixture {}",
                file: "Tests/X Tests/X Tests.swift"
            ).isEmpty
        )
    }
}

extension `Lint.Rule Tests`.`unfrozen public type Tests`.`Edge Case` {
    @Test
    func `a member of a public class is judged by its own access`() {
        let findings = `Lint.Rule Tests`.`unfrozen public type Tests`.findings(
            "public final class Box { public enum Kind { case one } }"
        )
        #expect(findings.count == 1)
    }
}

extension `Lint.Rule Tests`.`unfrozen public type Tests`.Integration {
    @Test
    func `repair writes frozen before the access modifier`() {
        let repaired = `Lint.Rule Tests`.`unfrozen public type Tests`.repaired(
            """
            @dynamicMemberLookup
            public struct Value<Base> {
                public let base: Base
            }

            public extension Value {
                indirect enum Tree { case leaf, node(Tree) }
            }
            """
        )
        #expect(
            repaired == """
                @dynamicMemberLookup
                @frozen public struct Value<Base> {
                    public let base: Base
                }

                public extension Value {
                    @frozen indirect enum Tree { case leaf, node(Tree) }
                }
                """
        )
        #expect(repaired.map { `Lint.Rule Tests`.`unfrozen public type Tests`.findings($0).isEmpty } == true)
    }
}
