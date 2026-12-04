import Byte
import GitHub
import Institute_Command
public import Institute_Model
import Institute_Repository_Policy
import Package_Manager
import Testing

@Suite
struct `Repository Policy BranchPin Tests` {
    @Test
    func `only a repository of rule-codes has a coordinate`() {
        #expect(Institute.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.description == "rule-codes/buffer")
        #expect(Institute.Repository.Coordinate(.init(owner: "swift-atoms", name: "swift-bool")) == nil)
        #expect(Institute.Repository.Coordinate(.init(owner: "apple", name: "swift-syntax")) == nil)
        #expect(Institute.Repository.Coordinate.bundle(of: nil, layer: nil) == "institute")
        #expect(Institute.Repository.Coordinate.bundle(of: .init(owner: "swift-ietf", name: "swift-rfc-3986"), layer: .standards) == "institute")
    }

    @Test
    func `repository deviations come from its metadata`() {
        let deviation = Institute.Repository.Policy.Deviation(
            metadata: """
                description: "A kernel"
                platforms: apple,linux  # no Windows API
                embedded-target: 'Kernel'
                settings:
                  platforms: ignored
                """
        )
        #expect(deviation == .init(platforms: "apple,linux", embeddedTarget: "Kernel"))
        #expect(Institute.Repository.Policy.Deviation(metadata: "description: x\n") == .init())
        #expect(Institute.Repository.Policy.Deviation.read(root: "/nonexistent") == .init())
    }

    @Test
    func `only non-main Institute branches refuse`() {
        let dependencies: [Package.Manifest.Dependency.SourceControl] = [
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

        let findings = Institute.Repository.Policy.BranchPin.findings(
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

extension `Repository Policy BranchPin Tests` {
    @Test
    func `a repository in rule-codes lints under the layer it states`() {
        #expect(Institute.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"), layer: .molecules)?.layer == .molecules)
        #expect(Institute.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"), layer: .molecules)?.bundle == "primitives")
        #expect(Institute.Repository.Coordinate(.init(owner: "rule-codes", name: "ietf-rfc-3986"), layer: .standards)?.bundle == "standards")
        #expect(Institute.Repository.Coordinate(.init(owner: "rule-codes", name: "json"), layer: .compositions)?.bundle == "institute")
        #expect(Institute.Repository.Coordinate.bundle(of: .init(owner: "rule-codes", name: "ietf-rfc-3986"), layer: .standards) == "standards")
        #expect(Institute.Repository.Coordinate.bundle(of: .init(owner: "rule-codes", name: "byte"), layer: .atoms) == "primitives")
        #expect(Institute.Repository.Coordinate.bundle(of: .init(owner: "coenttb", name: "example"), layer: .atoms) == "institute")
    }

    @Test
    func `a repository in rule-codes that states no layer has none`() {
        #expect(Institute.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.layer == nil)
        #expect(Institute.Repository.Coordinate(.init(owner: "rule-codes", name: "buffer"))?.bundle == "institute")
        #expect(Institute.Repository.Coordinate.bundle(of: .init(owner: "rule-codes", name: "ietf-rfc-3986"), layer: nil) == "institute")
    }

    @Test
    func `every layer reads back from its name`() {
        for layer in Institute.Layer.allCases {
            #expect(Institute.Layer(name: layer.name) == layer)
        }
        #expect(Institute.Layer(name: "primitives") == nil)
        #expect(Institute.Layer(name: "") == nil)
    }
}
