import Lint
import Linter_Rule_Rules
import Linter_Rule_Test_Support
import Rule
import Rule_Linter_Rule_Architecture
import Testing

extension Lint.Rule.Bundle.Test {
    @Suite
    struct `standard type path Tests` {}
}

extension Lint.Rule.Bundle.Test.`standard type path Tests` {
    static let fleet: Swift::Set<Swift::String> = [
        "nist", "nist-sp", "nist-sp-800", "nist-sp-800-38d", "ietf-rfc", "google", "google-robots-meta-tag", "w3c",
        "w3c-referrer-policy",
    ]

    static func findings(
        in repository: Swift::String,
        _ source: Swift::String,
        file: Swift::String,
        kind: Swift::String = "standard",
        namespaces: Swift::Set<Swift::String>? = nil
    ) -> [Diagnostic.Record] {
        let inventory = Rule.Inventory(rows: Self.fleet.map { .init(repository: .init(owner: "rule-codes", name: $0)) })
        let bundle = Lint.Rule.Bundle.rule.located(
            in: Rule.Repository.Coordinate(name: repository, kind: .standard),
            standing: Rule.Repository.Standing(
                kind: kind,
                namespaces: namespaces ?? inventory.namespaces(of: repository)
            )
        )
        let rule = bundle.first { $0.rule.id == Lint.Rule.`standard type path`.id }?.rule
        let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
        return rule?.observe(parsed, .warning).findings ?? []
    }

    @Test func `a title nested where the fleet has no repository gives one finding that names its compound name`() {
        let findings = Self.findings(
            in: "google-robots-meta-tag",
            "extension Google.Robots.Meta {\n    public struct Tag: Sendable {}\n}",
            file: "Sources/Google Robots Meta Tag/Google.Robots.Meta.Tag.swift"
        )
        #expect(findings.count == 1)
        #expect(findings.first?.message.contains("`Google.RobotsMetaTag`") == true)
    }

    @Test func `a single publication's compound title gives no finding`() {
        let source = """
            extension W3C {
                public enum ReferrerPolicy: Sendable {
                    case noReferrer
                }
            }
            extension W3C.ReferrerPolicy {
                public struct Header {}
            }
            extension UInt8 {}
            """
        let findings = Self.findings(
            in: "w3c-referrer-policy",
            source,
            file: "Sources/W3C Referrer Policy/W3C.ReferrerPolicy.swift"
        )
        #expect(findings.isEmpty)
    }

    @Test func `a series nested at each repository of the fleet gives no finding`() {
        let source = """
            extension NIST.SP.`800` {
                public enum `38D` {}
            }
            extension NIST.SP.`800`.`38D` {
                public struct GCM: Sendable {}
            }
            """
        let findings = Self.findings(
            in: "nist-sp-800-38d",
            source,
            file: "Sources/NIST SP 800-38D/NIST.SP.800.38D.swift"
        )
        #expect(findings.isEmpty)
    }

    @Test func `a nested type under the compound title that splits it gives a finding`() {
        let findings = Self.findings(
            in: "w3c-referrer-policy",
            "extension W3C { public enum Referrer {} }",
            file: "Sources/W3C Referrer Policy/W3C.Referrer.swift"
        )
        #expect(findings.count == 1)
    }

    @Test func `the rule does not apply outside a standard, nor without the fleet's repositories`() {
        let source = "extension Google.Robots.Meta { public struct Tag {} }"
        let file = "Sources/Google Robots Meta Tag/Google.Robots.Meta.Tag.swift"
        #expect(Self.findings(in: "google-robots-meta-tag", source, file: file, kind: "composition").isEmpty)
        let unknown = Lint.Rule.Bundle.rule.located(
            in: Rule.Repository.Coordinate(name: "google-robots-meta-tag", kind: .standard),
            standing: Rule.Repository.Standing(kind: "standard")
        )
        let rule = unknown.first { $0.rule.id == Lint.Rule.`standard type path`.id }?.rule
        #expect(rule?.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings.isEmpty == true)
    }

    @Test func `a file outside the primary target is not judged`() {
        let findings = Self.findings(
            in: "google-robots-meta-tag",
            "extension Google.Robots.Meta { public struct Tag {} }",
            file: "Sources/Google Robots Meta Tag Parsing/Google.Robots.Meta.Tag.swift"
        )
        #expect(findings.isEmpty)
    }
}
