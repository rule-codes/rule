import Byte
import GitHub
import Package_Manager
import Rule_Command
import Rule_Model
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
            #expect(Rule.Repository.Coordinate.bundle(of: nil, layer: nil) == "rule")
            #expect(Rule.Repository.Coordinate.bundle(of: .init(owner: "swift-ietf", name: "swift-rfc-3986"), layer: .standards) == "rule")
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
    func `a repository in rule-codes lints under the layer it states`() {
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"), layer: .molecules)?.layer == .molecules)
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"), layer: .molecules)?.bundle == "primitives")
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "ietf-rfc-3986"), layer: .standards)?.bundle == "standards")
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "json"), layer: .compositions)?.bundle == "rule")
        #expect(Rule.Repository.Coordinate.bundle(of: .init(owner: "rule-codes", name: "ietf-rfc-3986"), layer: .standards) == "standards")
        #expect(Rule.Repository.Coordinate.bundle(of: .init(owner: "rule-codes", name: "byte"), layer: .atoms) == "primitives")
        #expect(Rule.Repository.Coordinate.bundle(of: .init(owner: "coenttb", name: "example"), layer: .atoms) == "rule")
    }

    @Test
    func `a repository in rule-codes that states no layer has none`() {
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.layer == nil)
        #expect(Rule.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.bundle == "rule")
        #expect(Rule.Repository.Coordinate.bundle(of: .init(owner: "rule-codes", name: "ietf-rfc-3986"), layer: nil) == "rule")
    }

    @Test
    func `every layer reads back from its name`() {
        for layer in Rule.Layer.allCases {
            #expect(Rule.Layer(name: layer.name) == layer)
        }
        #expect(Rule.Layer(name: "primitives") == nil)
        #expect(Rule.Layer(name: "") == nil)
    }
}
