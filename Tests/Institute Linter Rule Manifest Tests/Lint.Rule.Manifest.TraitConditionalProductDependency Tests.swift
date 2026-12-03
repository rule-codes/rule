import Lint
import Linter_Rules_Test_Support
import Testing
import Text

@testable import Institute_Linter_Rule_Manifest

extension `Lint.Rule Tests` {
    @Suite
    struct `trait conditional product dependency Tests` {
        @Suite struct Unit {}
    }
}

extension `Lint.Rule Tests`.`trait conditional product dependency Tests`.Unit {
    @Test
    func `each conditioned product dependency is flagged at its edge`() {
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
                                    .target(name: "RFC 791 Core", condition: .when(traits: ["Text"])),
                                ]
                            ),
                            .target(name: "RFC 791 Core"),
                        ]
                    )
                    """,
                file: "Package.swift"
            ),
            .warning
        ).findings
        #expect(findings.map(\.location.line) == [8, 9])
        #expect(findings.first?.message.contains("`RFC 791` takes it under `Binary`") == true)
    }
}
