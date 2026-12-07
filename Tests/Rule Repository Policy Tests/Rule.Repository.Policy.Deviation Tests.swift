import Rule_Model
import Testing

@testable import Rule_Repository_Policy

extension Rule.Repository.Policy.Deviation {
    @Suite struct Test {
        @Test func `timeout-minutes is read beside platforms and embedded-target`() {
            let deviation = Rule.Repository.Policy.Deviation(
                metadata: """
                    description: "x"
                    platforms: apple
                    embedded-target: Core
                    timeout-minutes: 75 # the render tests are slow
                    readme:
                      family: E
                    """
            )
            #expect(deviation.platforms == "apple")
            #expect(deviation.embeddedTarget == "Core")
            #expect(deviation.timeout == "75")
        }

        @Test func `an absent timeout-minutes reads as empty`() {
            #expect(Rule.Repository.Policy.Deviation(metadata: "platforms: linux\n").timeout.isEmpty)
        }
    }
}

extension Rule.Repository.Policy.Deviation.Test {
    @Test func `a repository states its own layer`() {
        let deviation = Rule.Repository.Policy.Deviation(
            metadata: """
                description: "Buffers."
                layer: molecules
                readme:
                  family: A
                """
        )
        #expect(deviation.layer == "molecules")
        #expect(Rule.Layer(name: deviation.layer) == .molecules)
    }

    @Test func `a repository states its ci, and a comment after it is not read`() {
        let deviation = Rule.Repository.Policy.Deviation(metadata: "ci: per-issue # its own workflow runs the issues\n")
        #expect(deviation.ci == "per-issue")
    }

    @Test func `an absent layer reads as empty and names no layer`() {
        let deviation = Rule.Repository.Policy.Deviation(metadata: "platforms: linux\n")
        #expect(deviation.layer.isEmpty)
        #expect(Rule.Layer(name: deviation.layer) == nil)
    }
}

extension Rule.Repository.Policy.Deviation.Test {
    @Test func `a product lints under the product bundle`() {
        let deviation = Rule.Repository.Policy.Deviation(metadata: "class: product\n")
        #expect(deviation.kind == "product")
        #expect(Rule.Repository.Coordinate.bundle(of: nil, layer: nil, kind: deviation.kind) == "product")
        #expect(Rule.Repository.Coordinate.bundle(of: nil, layer: nil) == "rule")
    }
}

extension Rule.Repository.Policy.Deviation.Test {
    @Test func `a repository that states visibility private is not published`() {
        let deviation = Rule.Repository.Policy.Deviation(metadata: "class: product\nvisibility: private\n")
        #expect(deviation.visibility == "private")
        #expect(!deviation.published)
    }

    @Test func `a repository that states no visibility is published`() {
        #expect(Rule.Repository.Policy.Deviation(metadata: "layer: molecules\n").published)
    }
}
