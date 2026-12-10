public import Lint

extension Lint.Rule {
    public static let `host repository` = Lint.Rule(
        id: "host repository",
        default: .warning,
        controls: [
            .init(
                id: "host repository a leaf, an outside library, no executable and no tests",
                source: #"""
                    let package = Package(name: "acme-host", dependencies: [
                        .package(url: "https://github.com/acme/census-server", branch: "main"),
                        .package(url: "https://github.com/vapor/vapor", from: "4.0.0"),
                        .package(url: "https://github.com/rule-codes/http-server", branch: "main"),
                    ], targets: [.target(name: "Acme Host")])
                    """#,
                path: "Package.swift",
                expectation: .findings(4)
            ),
            .init(
                id: "host repository roots and rule.codes libraries",
                source: #"""
                    let package = Package(name: "acme-host", dependencies: [
                        .package(url: "https://github.com/coenttb/census", branch: "main"),
                        .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                        .package(url: "https://github.com/rule-codes/http-server", branch: "main"),
                    ], targets: [.executableTarget(name: "Acme Host"), .testTarget(name: "Acme Host Tests")])
                    """#,
                path: "Package.swift",
                expectation: .clean
            ),
            .init(
                id: "host repository a product is no host",
                source: #"let package = Package(name: "census", dependencies: [.package(url: "https://github.com/vapor/vapor", from: "4.0.0")])"#,
                path: "Package.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Seam.Manifest.observation(of: source, severity: severity, identifier: "host repository") { manifest in
                guard Lint.Seam.Role.isHost(manifest), let name = manifest.name else { return [] }
                let statement =
                    "[host repository] [R6]: a host repository composes product roots into one server: it depends "
                    + "only on product roots and on libraries of rule-codes and rule-forks, and has an executable "
                    + "target and a test target."
                var findings: [Lint.Seam.Manifest.Finding] = manifest.packages.compactMap { package in
                    let last = package.identity.split(separator: "-").last.map(Swift::String.init) ?? ""
                    let owner = package.url.flatMap(Lint.Seam.Role.owner(of:))
                    let library = owner.map { Lint.Seam.Role.libraries.contains($0) } ?? false
                    let leaf = !library && package.identity.contains("-") && Lint.Seam.Role.leaves.contains(last)
                    let outside = package.path == nil && !(owner.map { Lint.Seam.Role.products.contains($0) } ?? false)
                    guard leaf || outside else { return nil }
                    return .init(
                        node: package.node,
                        message: statement + " `\(name)` depends on `\(package.identity)`, "
                            + (leaf ? "a leaf; depend on its root." : "a library from outside; use a rule.codes library.")
                    )
                }
                guard let anchor = manifest.anchor else { return findings }
                if manifest.executables.isEmpty {
                    findings.append(.init(node: anchor, message: statement + " `\(name)` has no executable target."))
                }
                if manifest.tests.isEmpty {
                    findings.append(.init(node: anchor, message: statement + " `\(name)` has no test target."))
                }
                return findings
            }
        }
    )
}

extension Lint.Seam.Role {
    package static let products: Swift::Set<Swift::String> = ["coenttb", "rule-law", "rule-codes", "rule-forks"]

    package static func owner(of url: Swift::String) -> Swift::String? {
        let parts = url.split(separator: "/").map(Swift::String.init)
        guard let host = parts.firstIndex(where: { $0.hasSuffix("github.com") }), host + 1 < parts.count else {
            return nil
        }
        return parts[host + 1].lowercased()
    }
}
