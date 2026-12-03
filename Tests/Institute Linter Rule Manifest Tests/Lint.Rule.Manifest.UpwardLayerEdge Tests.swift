import Institute_Model
import Lint
import Linter_Rule_Scope
import Linter_Rules_Test_Support
import Testing

@testable import Institute_Linter_Rule_Manifest

extension `Lint.Rule Tests` {
    @Suite
    struct `upward layer edge Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
    }
}

extension `Lint.Rule Tests`.`upward layer edge Tests` {
    /// A folder holding the package `owner` and, beside it, the sibling checkouts; `checkouts` are written under the
    /// package's `.build/checkouts` and `siblings` beside the package, each with the layer it states.
    struct Fixture {
        let folder: Swift::String
        var root: Swift::String { folder + "/owner" }

        init(
            urls: [Swift::String],
            checkouts: [Swift::String: Swift::String] = [:],
            siblings: [Swift::String: Swift::String] = [:]
        ) throws {
            folder = try Lint.Source.Fixture.temporaryRoot(prefix: "upward-layer-edge-tests-")
            let manifest = "let package = Package(name: \"owner\", dependencies: ["
                + urls.map { ".package(url: \"\($0)\", branch: \"main\")" }.joined(separator: ", ")
                + "])"
            try Lint.Source.Fixture.write(manifest, to: folder + "/owner/Package.swift")
            for (name, layer) in checkouts {
                try Lint.Source.Fixture.write(
                    "layer: \(layer)\n",
                    to: folder + "/owner/.build/checkouts/\(name)/.github/metadata.yaml"
                )
            }
            for (name, layer) in siblings {
                try Lint.Source.Fixture.write("layer: \(layer)\n", to: folder + "/\(name)/.github/metadata.yaml")
            }
        }

        func observation(layer: Institute.Layer?) -> Lint.Rule.Observation {
            defer { Lint.Source.Fixture.remove(folder) }
            let path = root + "/Package.swift"
            let parsed = Lint.Source.parsed(
                from: Lint.Scope.File.text(at: path) ?? "",
                file: path,
                path: Lint.Source.Path("Package.swift")
            )
            return Lint.Rule.`upward layer edge`(in: Institute.Repository.Coordinate(name: "owner", layer: layer))
                .observe(parsed, .warning)
        }
    }
}

extension `Lint.Rule Tests`.`upward layer edge Tests`.Unit {
    @Test
    func `an atoms package on a standards and a compositions checkout is flagged per edge`() throws {
        let observation = try `Lint.Rule Tests`.`upward layer edge Tests`.Fixture(
            urls: [
                "https://github.com/rule-codes/byte",
                "https://github.com/rule-codes/buffer",
                "https://github.com/rule-codes/ietf-rfc-3986",
                "https://github.com/rule-codes/json.git",
            ],
            checkouts: ["byte": "atoms", "buffer": "molecules", "ietf-rfc-3986": "standards", "json": "compositions"]
        ).observation(layer: .atoms)
        #expect(observation.coverage == .measured)
        #expect(observation.findings.count == 2)
        #expect(observation.findings.first?.message.hasPrefix("[upward layer edge] [PACKAGE-LAYER-DIRECTION]:") == true)
        #expect(observation.findings.first?.message.contains("`ietf-rfc-3986`, which states the standards layer") == true)
    }

    @Test
    func `atoms and molecules are one layer, in either direction`() throws {
        let molecules = try `Lint.Rule Tests`.`upward layer edge Tests`.Fixture(
            urls: ["https://github.com/rule-codes/byte"],
            checkouts: ["byte": "atoms"]
        ).observation(layer: .molecules)
        let atoms = try `Lint.Rule Tests`.`upward layer edge Tests`.Fixture(
            urls: ["https://github.com/rule-codes/buffer"],
            checkouts: ["buffer": "molecules"]
        ).observation(layer: .atoms)
        #expect(molecules.findings.isEmpty)
        #expect(atoms.findings.isEmpty)
        #expect(atoms.applicability == .applicable)
    }

    @Test
    func `the layer is read from a sibling checkout when the package has none`() throws {
        let observation = try `Lint.Rule Tests`.`upward layer edge Tests`.Fixture(
            urls: ["https://github.com/rule-codes/json"],
            siblings: ["json": "compositions"]
        ).observation(layer: .standards)
        #expect(observation.findings.count == 1)
    }
}

extension `Lint.Rule Tests`.`upward layer edge Tests`.`Edge Case` {
    @Test
    func `a dependency that states no layer is not judged`() throws {
        let observation = try `Lint.Rule Tests`.`upward layer edge Tests`.Fixture(
            urls: ["https://github.com/swiftlang/swift-syntax.git", "https://github.com/rule-codes/json"]
        ).observation(layer: .atoms)
        #expect(observation.findings.isEmpty)
    }

    @Test
    func `a compositions package may depend on every layer`() throws {
        let observation = try `Lint.Rule Tests`.`upward layer edge Tests`.Fixture(
            urls: ["https://github.com/rule-codes/byte", "https://github.com/rule-codes/ietf-rfc-3986"],
            checkouts: ["byte": "atoms", "ietf-rfc-3986": "standards"]
        ).observation(layer: .compositions)
        #expect(observation.findings.isEmpty)
    }

    @Test
    func `a repository that states no layer, or the control layer, is inapplicable`() throws {
        let unstated = try `Lint.Rule Tests`.`upward layer edge Tests`.Fixture(
            urls: ["https://github.com/rule-codes/json"],
            checkouts: ["json": "compositions"]
        ).observation(layer: nil)
        let control = try `Lint.Rule Tests`.`upward layer edge Tests`.Fixture(
            urls: ["https://github.com/rule-codes/json"],
            checkouts: ["json": "compositions"]
        ).observation(layer: .control)
        #expect(unstated.applicability == .inapplicable)
        #expect(control.applicability == .inapplicable)
    }
}
