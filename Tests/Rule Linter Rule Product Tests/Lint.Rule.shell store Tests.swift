import Lint
import Rule_Linter_Rule_Product
import Testing

extension `Lint.Rule Tests` {
    @Suite
    struct `shell store Tests` {
        @Test
        func `each shell target that depends on a store is flagged, and its tests are not`() {
            let findings = Lint.Rule.`shell store`.findings(
                """
                let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                    .target(name: "Census CLI", dependencies: [
                        .product(name: "Census", package: "census"),
                        .product(name: "Census Store", package: "census"),
                    ]),
                    .testTarget(name: "Census CLI Tests", dependencies: [.product(name: "Census Store", package: "census")]),
                ])
                """,
                at: "census-cli/Package.swift"
            )
            #expect(findings.map(\.location.line) == [4])
            #expect(findings.first?.message.contains("`Census CLI` depends on `Census Store`") == true)
        }

        @Test
        func `the root's command and mcp are shells, and its use case and test support are not`() {
            let findings = Lint.Rule.`shell store`.findings(
                """
                let package = Package(name: "census", targets: [
                    .target(name: "Census MCP", dependencies: ["Census Store"]),
                    .target(name: "Census Survey", dependencies: ["Census Store"]),
                    .target(name: "Census Test Support", dependencies: ["Census Store"]),
                ])
                """,
                at: "Package.swift"
            )
            #expect(findings.map(\.location.line) == [2])
        }

        @Test
        func `a film leaf is no shell`() {
            let findings = Lint.Rule.`shell store`.findings(
                """
                let package = Package(name: "census-film", dependencies: [.package(name: "census", path: "..")], targets: [
                    .target(name: "Census Film", dependencies: [.product(name: "Census Store", package: "census")]),
                ])
                """,
                at: "census-film/Package.swift"
            )
            #expect(findings.isEmpty)
        }
    }
}
