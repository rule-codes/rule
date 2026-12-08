import Byte
import GitHub
import Package_Manager
import Rule
import Rule_Command
import Rule_Repository_Policy
import Testing

extension Rule.Repository.Policy.Branch {
    @Suite
    struct Test {
        @Test
        func `only a repository of rule-codes has a coordinate`() {
            #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.description == "rule-codes/buffer")
            #expect(Rule.Repository.Coordinate(.init(owner: "swift-atoms", name: "swift-bool")) == nil)
            #expect(Rule.Repository.Coordinate(.init(owner: "apple", name: "swift-syntax")) == nil)
        }

        @Test
        func `repository deviations come from its metadata`() {
            let deviation = Rule.Repository.Policy.Deviation(
                metadata: """
                    description: "A kernel"
                    platforms: apple,linux  # no Windows API
                    embedded-target: 'Kernel'
                    settings:
                      platforms: ignored
                    """
            )
            #expect(deviation == .init(platforms: "apple,linux", embeddedTarget: "Kernel"))
            #expect(Rule.Repository.Policy.Deviation(metadata: "description: x\n") == .init())
            #expect(Rule.Repository.Policy.Deviation.read(root: "/nonexistent") == .init())
        }

        @Test
        func `only non-main Rule branches refuse`() {
            let dependencies: [Package.Manifest.Dependency.Repository] = [
                .init(
                    url: Package.Manifest.Dependency.Location("https://github.com/swift-foundations/swift-alpha.git")!,
                    branch: "feature/x",
                    document: "Package.swift"
                ),
                .init(
                    url: Package.Manifest.Dependency.Location("https://github.com/swift-foundations/swift-beta.git")!,
                    branch: "main",
                    document: "Package.swift"
                ),
                .init(
                    url: Package.Manifest.Dependency.Location("https://github.com/elsewhere/swift-gamma.git")!,
                    branch: "feature/x",
                    document: "Package.swift"
                ),
            ]

            let findings = Rule.Repository.Policy.Branch.findings(
                in: dependencies,
                organizations: ["swift-foundations"]
            )

            #expect(
                findings == [
                    .init(
                        document: "Package.swift",
                        url: Package.Manifest.Dependency.Location("https://github.com/swift-foundations/swift-alpha.git")!,
                        branch: "feature/x"
                    )
                ]
            )
        }
    }
}

extension Rule.Repository.Policy.Branch.Test {
    @Test
    func `a repository lints under the kind it states, in any organization`() {
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"), kind: .atom)?.kind == .atom)
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"), kind: .atom)?.bundle == "primitives")
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "ietf-rfc-3986"), kind: .standard)?.bundle == "standards")
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "json"), kind: .composition)?.bundle == "rule")
        #expect(Rule.Repository.Coordinate.bundle(kind: "standard") == "standards")
        #expect(Rule.Repository.Coordinate.bundle(kind: "atom") == "primitives")
        #expect(Rule.Repository.Coordinate.bundle(kind: "composition") == "rule")
    }

    @Test
    func `a repository that states no library kind has none`() {
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.kind == nil)
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.bundle == "rule")
        #expect(Rule.Repository.Coordinate.bundle(kind: "") == "rule")
        #expect(Rule.Repository.Coordinate.bundle(kind: "host") == "rule")
    }

    @Test
    func `every kind reads back from its name`() {
        for kind in Rule.Kind.allCases {
            #expect(Rule.Kind(name: kind.name) == kind)
        }
        #expect(Rule.Kind(name: "primitives") == nil)
        #expect(Rule.Kind(name: "") == nil)
    }
}
