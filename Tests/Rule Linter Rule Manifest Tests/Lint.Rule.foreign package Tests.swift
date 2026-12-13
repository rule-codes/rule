import Lint
import Linter_Rule_Test_Support
import Testing

@testable import Rule_Linter_Rule_Manifest

extension `Lint.Rule Tests` {
    @Suite
    struct `foreign package Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }
}

extension `Lint.Rule Tests`.`foreign package Tests`.Unit {
    @Test
    func `the owner of a GitHub URL is read in each form`() {
        #expect(manifestForeignPackageOwner("https://github.com/rule-codes/json") == "rule-codes")
        #expect(manifestForeignPackageOwner("https://github.com/Rule-Codes/json.git") == "rule-codes")
        #expect(manifestForeignPackageOwner("git@github.com:openai/openai-swift.git") == "openai")
        #expect(manifestForeignPackageOwner("ssh://git@github.com/apple/swift-nio") == "apple")
    }
}

extension `Lint.Rule Tests`.`foreign package Tests`.`Edge Case` {
    @Test
    func `a URL of another host has no owner of the organization`() {
        #expect(manifestForeignPackageOwner("https://gitlab.com/rule-codes/json") == nil)
        #expect(manifestForeignPackageOwner("https://github.com/") == nil)
    }

    @Test
    func `each foreign package is one finding`() {
        let source = """
            let package = Package(
                name: "Fixture",
                dependencies: [
                    .package(url: "https://github.com/rule-codes/json", branch: "main"),
                    .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
                    .package(url: "https://gitlab.com/rule-codes/json", branch: "main"),
                ]
            )
            """
        let observation = Lint.Rule.`foreign package`.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .warning)
        #expect(observation.findings.count == 2)
        #expect(observation.findings[0].message.hasPrefix("[foreign package] [PACKAGE-FOREIGN]:"))
    }
}
