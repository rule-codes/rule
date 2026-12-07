import Lint
import Rule_Linter_Rule_Product
import Testing

extension `Lint.Rule Tests` {
    @Suite
    struct `layer import Tests` {
        @Test
        func `a root test target on a WebKit or CloudKit adapter is flagged`() {
            let findings = Lint.Rule.`layer import`.findings(
                """
                let package = Package(
                    name: "census",
                    targets: [
                        .target(name: "Census"),
                        .testTarget(name: "Census Tests", dependencies: [
                            "Census",
                            "Census WebKit",
                            .product(name: "SQLite CloudKit", package: "sqlite"),
                        ]),
                    ]
                )
                """,
                at: "Package.swift"
            )
            #expect(findings.count == 2)
        }
    }
}
