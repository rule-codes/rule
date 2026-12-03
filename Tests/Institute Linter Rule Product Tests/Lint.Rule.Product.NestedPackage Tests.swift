import Institute_Linter_Rule_Product
import Lint
import Testing

@Suite
struct `nested package Tests` {
    @Test
    func `a leaf without a heavy package and with a stray name gives two findings`() {
        let findings = Lint.Rule.`nested package`.findings(
            """
            let package = Package(
                name: "app",
                dependencies: [.package(name: "nl.census", path: "..")],
                targets: [.target(name: "NL Census App", dependencies: [.product(name: "NL Census", package: "nl.census")])]
            )
            """,
            at: "app/Package.swift"
        )
        #expect(findings.count == 2)
        #expect(findings.last?.message.contains("`nl-census-app`") == true)
    }

    @Test
    func `an instance tool leaf with a driver is clean`() {
        let findings = Lint.Rule.`nested package`.findings(
            """
            let package = Package(
                name: "nl-census-cli",
                dependencies: [
                    .package(name: "nl.census", path: ".."),
                    .package(url: "https://github.com/rule-codes/sqlite", branch: "main"),
                ],
                targets: [.executableTarget(name: "NL Census Tool")]
            )
            """,
            at: "nl-census-cli/Package.swift"
        )
        #expect(findings.isEmpty)
    }
}
