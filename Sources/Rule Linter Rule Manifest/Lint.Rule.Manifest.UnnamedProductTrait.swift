internal import File_System
public import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
internal import SwiftSyntax

extension Lint.Rule {
    /// I7, the consumer's half: each consumer names the traits it uses. A product whose target's source is wholly
    /// inside `#if <Trait>` is an empty module without that trait, so a manifest that takes the product names the
    /// trait where it declares the package. The dependency is read from its sibling checkout `../<identity>` or,
    /// failing that, from `.build/checkouts/<identity>`: every dependency is the head of `main`, and a resolved copy
    /// can be days behind it. A local dependency is read from its `path:`. A dependency that is not on disk is not
    /// judged.
    public static let `unnamed product trait` = Lint.Rule(
        id: "unnamed product trait",
        default: .warning,
        controls: [
            .init(
                id: "unnamed product trait without dependency checkouts",
                source: "let package = Package(name: \"owner\", dependencies: ["
                    + ".package(url: \"https://github.com/rule-codes/http-router\", branch: \"main\")], targets: ["
                    + ".target(name: \"Owner\", dependencies: ["
                    + ".product(name: \"HTTP Router Reply\", package: \"http-router\")])])",
                path: "Package.swift",
                expectation: .clean
            )
        ],
        observe: { source, severity in
            let root = manifestPackageRoot(source)
            return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "unnamed product trait") {
                graph in
                guard let root else { return [] }
                return manifestUnnamedProductTraitFindings(graph, root: root)
            }
        }
    )
}

/// The traits of the package at `checkout` that gate every file of `target` there: the identifiers every gated file's
/// `#if` names, kept when the package declares them as traits. Empty when a file has content outside an `#if`, when
/// the target has no content, or when the folder cannot be read.
internal func manifestTargetTraitGate(
    of target: ManifestGraph.Target,
    in graph: ManifestGraph,
    checkout: Swift::String
) -> Swift::Set<Swift::String> {
    let directory: File.Directory
    do { directory = try File.Directory(validating: checkout + "/" + target.directory) } catch { return [] }
    var gates: Swift::Set<Swift::String>?
    for path in Lint.Scope.File.sources(under: directory) {
        guard let text = Lint.Scope.File.text(at: Swift::String(path.map { $0 == "\\" ? "/" : $0 })) else { return [] }
        switch ManifestSourceFacts.Gate(statements: Parser.parse(source: text).statements) {
        case .gated(let identifiers): gates = (gates ?? identifiers).intersection(identifiers)
        case .none: continue
        case .open: return []
        }
    }
    return (gates ?? []).intersection(graph.traits)
}

internal func manifestUnnamedProductTraitFindings(
    _ graph: ManifestGraph,
    root: Swift::String
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []
    for dependency in graph.dependencies {
        let checkouts =
            dependency.path.map { [root + "/" + $0] }
            ?? [root + "/../" + dependency.identity, root + "/.build/checkouts/" + dependency.identity]
        guard let checkout = checkouts.first(where: { Lint.Scope.File.isFile($0 + "/Package.swift") }),
            let upstream = ManifestPackageSources.graph(root: checkout)
        else { continue }
        var judged: Swift::Set<Swift::String> = []
        for target in graph.targets {
            for edge in target.edges {
                guard case .product(let product, let package) = edge.reference,
                    package.lowercased() == dependency.identity || package.lowercased() == dependency.name,
                    judged.insert(product).inserted,
                    let declared = upstream.products.first(where: { $0.name == product })
                else { continue }
                for name in declared.targets {
                    guard let owner = upstream.target(named: name) else { continue }
                    let gate = manifestTargetTraitGate(of: owner, in: upstream, checkout: checkout)
                    guard !gate.isEmpty, gate.isDisjoint(with: dependency.requested) else { continue }
                    let traits = gate.sorted().map { "`\($0)`" }.joined(separator: " or ")
                    findings.append(
                        (
                            edge.position,
                            "[unnamed product trait] [I7]: each consumer names the traits it uses: a manifest that "
                                + "takes a product whose target's source is wholly behind a trait names that trait "
                                + "where it declares the package. `\(target.name)` takes `\(product)` of "
                                + "`\(dependency.identity)`, whose target `\(name)` is behind the trait \(traits), and "
                                + "the declaration of `\(dependency.identity)` does not name it: without the trait "
                                + "the module is empty, and its names are not found."
                        )
                    )
                    break
                }
            }
        }
    }
    return findings
}
