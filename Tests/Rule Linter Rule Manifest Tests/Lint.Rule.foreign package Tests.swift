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
    func `each package outside rule-codes and the toolchain is one finding`() {
        let source = """
            let package = Package(
                name: "Fixture",
                dependencies: [
                    .package(url: "https://github.com/rule-codes/json", branch: "main"),
                    .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
                    .package(url: "https://github.com/swiftlang/swift-testing", branch: "main"),
                    .package(url: "https://github.com/apple/swift-nio", from: "2.0.0"),
                    .package(url: "https://gitlab.com/rule-codes/json", branch: "main"),
                    .package(url: "https://gitlab.com/swiftlang/swift-syntax", branch: "main"),
                ]
            )
            """
        let observation = Lint.Rule.`foreign package`.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .error)
        #expect(observation.findings.count == 3)
        #expect(observation.findings.map { "\($0.location.line)" } == ["7", "8", "9"])
        #expect(observation.findings[0].message.hasPrefix("[foreign package] [PACKAGE-FOREIGN]:"))
    }

    @Test
    func `the rule outside the organization has a control and finds nothing`() {
        let rule = Lint.Rule.`foreign package outside the organization`
        #expect(!rule.controls.isEmpty)
        let source = "let package = Package(name: \"Fixture\", dependencies: [.package(url: \"https://github.com/apple/swift-nio\", from: \"2.0.0\")])"
        let observation = rule.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .error)
        #expect(observation.findings.isEmpty)
    }
}
