public import Lint

extension Lint.Rule {
    public static let `instance dependency` = Lint.Rule(
        id: "instance dependency",
        default: .warning,
        controls: [
            .init(
                id: "instance dependency in a product",
                source: #"""
                    let package = Package(name: "census", dependencies: [
                        .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                    ], targets: [.target(name: "Census")])
                    """#,
                path: "Package.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "instance dependency an instance names its product, a host its instances",
                source: #"""
                    let package = Package(name: "nl.census", dependencies: [
                        .package(url: "https://github.com/rule-codes/census", branch: "main"),
                        .package(url: "https://github.com/rule-codes/rule.codes", branch: "main"),
                    ], targets: [.target(name: "NL Census")])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "instance dependency a host composes instances",
                source: #"""
                    let package = Package(name: "rule-law-host", dependencies: [
                        .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                    ], targets: [.executableTarget(name: "Rule Law Host")])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "instance dependency") { manifest in
                guard !Lint.Seam.Role.isHost(manifest) else { return [] }
                let own = Lint.Seam.Role.instance(of: manifest)
                return manifest.packages.compactMap { package in
                    guard let code = Lint.Seam.Role.code(of: package.identity),
                        own.map({ "\($0.code).\($0.product)" != package.identity }) ?? true
                    else { return nil }
                    return .init(
                        node: package.node,
                        message: "[instance dependency] [R9]: an instance holds one owner's or one jurisdiction's "
                            + "values for a product, and only a host repository composes it. `\(manifest.name ?? "")` "
                            + "depends on the instance `\(package.identity)` (`\(code)`); move what it needs into the "
                            + "product root, or compose the two in a host repository."
                    )
                }
            }
        }
    )
}

extension Lint.Seam.Role {
    package static func code(of identity: Swift::String) -> Swift::String? {
        guard let dot = identity.firstIndex(of: ".") else { return nil }
        let code = identity[..<dot]
        let rest = identity[identity.index(after: dot)...]
        guard (2...3).contains(code.count), code.allSatisfy({ ("a"..."z").contains($0) }), !rest.isEmpty else {
            return nil
        }
        return Swift::String(code)
    }
}
