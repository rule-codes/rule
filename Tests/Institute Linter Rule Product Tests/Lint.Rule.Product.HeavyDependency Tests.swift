import Institute_Linter_Rule_Product
import Lint
import Testing
import Text

@Suite
struct `heavy dependency Tests` {
    @Test
    func `a driver, a server bridge and a system library in a root are flagged`() {
        let findings = Lint.Rule.`heavy dependency`.findings(
            """
            let package = Package(
                name: "census",
                targets: [
                    .target(name: "Census Store", dependencies: [.product(name: "SQLite", package: "sqlite")]),
                    .target(name: "Census Site", dependencies: [.product(name: "HTTP Server Hummingbird", package: "http-server")]),
                    .systemLibrary(name: "CSQLite"),
                    .target(name: "Census", dependencies: [.product(name: "SQL", package: "sql")]),
                    .testTarget(name: "Census Store Tests", dependencies: [.product(name: "SQLite", package: "sqlite")]),
                ]
            )
            """,
            at: "Package.swift"
        )
        #expect(findings.map(\.location.line) == [4, 5, 6])
        #expect(findings.first?.message.contains("`Census Store` links `SQLite` of `sqlite`") == true)
    }

    @Test
    func `a leaf is not judged`() {
        let observation = Lint.Rule.`heavy dependency`.observation(
            """
            let package = Package(
                name: "census-server",
                dependencies: [.package(name: "census", path: "..")],
                targets: [.target(name: "Census Server", dependencies: [.product(name: "PostgreSQL", package: "postgresql")])]
            )
            """,
            at: "census-server/Package.swift"
        )
        #expect(observation.applicability == .inapplicable)
    }
}
