import Lint
import Linter_Rule_Test_Support
import SwiftParser
import Testing
import Text

@testable import Rule_Linter_Rule_Manifest

extension `Lint.Rule Tests` {
    @Suite
    struct `trait conditional product dependency Tests` {
        @Suite struct Unit {}
    }
}

extension `Lint.Rule Tests`.`trait conditional product dependency Tests` {
    static func findings(
        _ manifest: Swift::String,
        gates: [Swift::String: Swift::Set<Swift::String>] = [:]
    ) -> [Swift::String] {
        manifestTraitConditionalProductDependencyFindings(Manifest.Graph(tree: Parser.parse(source: manifest))) {
            gates[$0] ?? []
        }.map(\.message)
    }
}

extension `Lint.Rule Tests`.`trait conditional product dependency Tests`.Unit {
    @Test
    func `a trait conditioned product dependency is clean`() {
        let findings = Lint.Rule.`trait conditional product dependency`.observe(
            Lint.Source.parsed(
                from: """
                    let package = Package(
                        name: "ietf-rfc-791",
                        traits: [.trait(name: "Binary"), .trait(name: "Text")],
                        targets: [
                            .target(
                                name: "RFC 791",
                                dependencies: [
                                    .product(name: "Binary", package: "binary", condition: .when(traits: ["Binary"])),
                                    .product(name: "Text", package: "text", condition: .when(traits: ["Text"])),
                                ]
                            ),
                        ]
                    )
                    """,
                file: "Package.swift"
            ),
            .warning
        ).findings
        #expect(findings.isEmpty)
    }

    @Test
    func `an unconditional product dependency of a target behind one trait asks for the condition`() {
        let findings = `Lint.Rule Tests`.`trait conditional product dependency Tests`.findings(
            """
            let package = Package(
                name: "owner",
                traits: [.trait(name: "Pattern")],
                targets: [
                    .target(name: "Owner"),
                    .target(name: "Owner Glob", dependencies: ["Owner", .product(name: "Glob", package: "glob")]),
                ]
            )
            """,
            gates: ["Owner Glob": ["Pattern"]]
        )
        #expect(findings.count == 1)
        #expect(findings.first?.contains("add `condition: .when(traits: [\"Pattern\"])`") == true)
    }

    @Test
    func `an unconditional product dependency of an ungated target is clean`() {
        let findings = `Lint.Rule Tests`.`trait conditional product dependency Tests`.findings(
            """
            let package = Package(
                name: "owner",
                traits: [.trait(name: "Pattern")],
                targets: [.target(name: "Owner", dependencies: [.product(name: "Glob", package: "glob")])]
            )
            """
        )
        #expect(findings.isEmpty)
    }

    @Test
    func `a condition on an implied trait keeps the old form while toolchain issue 49 is open`() {
        let findings = `Lint.Rule Tests`.`trait conditional product dependency Tests`.findings(
            """
            let package = Package(
                name: "owner",
                traits: [.trait(name: "Full", enabledTraits: ["Pattern"]), .trait(name: "Pattern")],
                targets: [
                    .target(
                        name: "Owner Glob",
                        dependencies: [.product(name: "Glob", package: "glob", condition: .when(traits: ["Pattern"]))]
                    ),
                ]
            )
            """
        )
        #expect(findings.count == 1)
        #expect(findings.first?.contains("rule-codes/toolchain-issues#49") == true)
        #expect(findings.first?.contains("`Owner Glob` takes it under `Pattern`") == true)
    }

    @Test
    func `a target behind an implied trait keeps its product dependency unconditional`() {
        let findings = `Lint.Rule Tests`.`trait conditional product dependency Tests`.findings(
            """
            let package = Package(
                name: "owner",
                traits: [.trait(name: "Full", enabledTraits: ["Pattern"]), .trait(name: "Pattern")],
                targets: [.target(name: "Owner Glob", dependencies: [.product(name: "Glob", package: "glob")])]
            )
            """,
            gates: ["Owner Glob": ["Pattern"]]
        )
        #expect(findings.isEmpty)
    }
}
