import Byte
import GitHub_Standard
import Institute_Command
public import Institute_Model
import Institute_Repository_Policy
import Package_Manager
import Testing

@Suite
struct `Repository Policy BranchPin Tests` {
    @Test
    func `the lint bundle follows the owner's organization`() {
        #expect(Institute.Repository.Coordinate("swift-atoms/swift-bool")?.organization.lintBundle == "primitives")
        #expect(Institute.Repository.Coordinate("swift-molecules/swift-pool")?.organization.lintBundle == "primitives")
        #expect(Institute.Repository.Coordinate("swift-ietf/swift-rfc-3986")?.organization.lintBundle == "standards")
        #expect(Institute.Repository.Coordinate("swift-compositions/swift-kernel")?.organization.lintBundle == "institute")
        #expect(Institute.Repository.Coordinate("swift-institute/institute")?.organization.lintBundle == "institute")
        #expect(Institute.Repository.Coordinate("apple/swift-syntax") == nil)
        #expect(Institute.Organization.lintBundle(forRepository: nil) == "institute")
        #expect(Institute.Organization.lintBundle(forRepository: "swift-ietf/swift-rfc-3986") == "standards")
        #expect(Institute.Organization.lintBundle(forRepository: "coenttb/example") == "institute")
        #expect(Institute.Organization.`swift-ietf`.implementsExternalSpecification == true)
        #expect(Institute.Organization.`swift-atoms`.implementsExternalSpecification == nil)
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
        #expect(Institute.Repository.Coordinate("rule-codes/buffer", layer: .molecules)?.layer == .molecules)
        #expect(Institute.Repository.Coordinate("rule-codes/buffer", layer: .molecules)?.bundle == "primitives")
        #expect(Institute.Repository.Coordinate("rule-codes/ietf-rfc-3986", layer: .standards)?.bundle == "standards")
        #expect(Institute.Repository.Coordinate("rule-codes/json", layer: .compositions)?.bundle == "institute")
        #expect(Institute.Repository.Coordinate.bundle(of: "rule-codes/ietf-rfc-3986", layer: .standards) == "standards")
        #expect(Institute.Repository.Coordinate.bundle(of: "rule-codes/byte", layer: .atoms) == "primitives")
        #expect(Institute.Repository.Coordinate.bundle(of: "coenttb/example", layer: .atoms) == "institute")
    }

    @Test
    func `a repository in rule-codes that states no layer has none`() {
        #expect(Institute.Repository.Coordinate("rule-codes/buffer")?.layer == nil)
        #expect(Institute.Repository.Coordinate("rule-codes/buffer")?.bundle == "institute")
        #expect(Institute.Organization.`rule-codes`.layer == nil)
        #expect(Institute.Organization.lintBundle(forRepository: "rule-codes/ietf-rfc-3986") == "institute")
    }

    @Test
    func `a stated layer comes before the organization's`() {
        #expect(Institute.Repository.Coordinate("swift-atoms/swift-byte", layer: .standards)?.bundle == "standards")
        #expect(Institute.Repository.Coordinate("swift-atoms/swift-byte", layer: nil)?.bundle == "primitives")
    }

    @Test
    func `every layer reads back from its name`() {
        for layer in Institute.Organization.Layer.allCases {
            #expect(Institute.Organization.Layer(name: layer.name) == layer)
        }
        #expect(Institute.Organization.Layer(name: "primitives") == nil)
        #expect(Institute.Organization.Layer(name: "") == nil)
    }
}
