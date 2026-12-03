import Institute_Model
import Testing

@testable import Institute_Repository_Policy

@Suite struct `Institute.Repository.Policy.Deviation metadata` {
    @Test func `timeout-minutes is read beside platforms and embedded-target`() {
        let deviation = Institute.Repository.Policy.Deviation(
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
        #expect(Institute.Repository.Policy.Deviation(metadata: "platforms: linux\n").timeout == "")
    }
}

extension `Institute.Repository.Policy.Deviation metadata` {
    @Test func `a repository states its own layer`() {
        let deviation = Institute.Repository.Policy.Deviation(
            metadata: """
                description: "Buffers."
                layer: molecules
                readme:
                  family: A
                """
        )
        #expect(deviation.layer == "molecules")
        #expect(Institute.Layer(name: deviation.layer) == .molecules)
    }

    @Test func `an absent layer reads as empty and names no layer`() {
        let deviation = Institute.Repository.Policy.Deviation(metadata: "platforms: linux\n")
        #expect(deviation.layer == "")
        #expect(Institute.Layer(name: deviation.layer) == nil)
    }
}

extension `Institute.Repository.Policy.Deviation metadata` {
    @Test func `a product lints under the product bundle`() {
        let deviation = Institute.Repository.Policy.Deviation(metadata: "class: product\n")
        #expect(deviation.kind == "product")
        #expect(Institute.Repository.Coordinate.bundle(of: nil, layer: nil, kind: deviation.kind) == "product")
        #expect(Institute.Repository.Coordinate.bundle(of: nil, layer: nil) == "institute")
    }
}
