public import Lint
internal import Linter_Rule_Scope
public import Rule_Model
internal import Rule_Repository_Policy
internal import SwiftSyntax

extension Lint.Rule {
    public static let `upward layer edge` = Lint.Rule.`upward layer edge`(in: nil)

    /// A package depends on its own layer and the layers below it. The package's layer is the one `repository` states;
    /// each dependency's is the one the dependency states with `layer:` in its own `.github/metadata.yaml`, read from
    /// its checkout under `.build/checkouts/<identity>` or, failing that, its sibling checkout `../<identity>`. A
    /// dependency that states no layer (a package outside rule-codes, or one not checked out) is not judged.
    public static func `upward layer edge`(in repository: Rule_Model::Rule.Repository.Coordinate?) -> Lint.Rule {
        Lint.Rule(
            id: "upward layer edge",
            default: .warning,
            controls: [
                .init(
                    id: "upward layer edge without dependency checkouts",
                    source: "let package = Package(name: \"owner\", dependencies: ["
                        + ".package(url: \"https://github.com/rule-codes/json\", branch: \"main\")])",
                    path: "Package.swift",
                    expectation: .clean,
                    applicability: manifestUpwardLayerEdgeApplicability(repository)
                )
            ],
            observe: { source, severity in
                guard let layer = repository?.layer, layer != .control, manifestIsRootManifest(source) else {
                    return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
                }
                let root = manifestPackageRoot(source)
                return Lint.Rule.manifestGraphObservation(source, severity: severity, identifier: "upward layer edge") {
                    graph in
                    guard let root else { return [] }
                    return manifestUpwardLayerEdgeFindings(graph, layer: layer, root: root)
                }
            }
        )
    }
}

private func manifestUpwardLayerEdgeApplicability(
    _ repository: Rule_Model::Rule.Repository.Coordinate?
) -> Lint.Rule.Observation.Applicability {
    guard let layer = repository?.layer, layer != .control else { return .inapplicable }
    return .applicable
}

/// The folder that holds the manifest `source`: its absolute root, or the working directory when the linter reads it
/// as `./Package.swift`.
internal func manifestPackageRoot(_ source: borrowing Lint.Source.Parsed) -> Swift::String? {
    if let root = Lint.Scope.File.root(of: source) { return root }
    let file = Swift::String(source.file.name.path.map { $0 == "\\" ? "/" : $0 })
    let relative = ManifestPackageSources.relative(source)
    guard !relative.isEmpty, file == "./" + relative else { return nil }
    return "."
}

/// The layer the package `identity` states in its own metadata, read from its checkout beside the package at `root`.
internal func manifestStatedLayer(of identity: Swift::String, root: Swift::String) -> Rule_Model::Rule.Layer? {
    for checkout in [root + "/.build/checkouts/" + identity, root + "/../" + identity]
    where Lint.Scope.File.isFile(checkout + "/" + Rule_Model::Rule.Repository.Policy.Deviation.path) {
        return Rule_Model::Rule.Layer(name: Rule_Model::Rule.Repository.Policy.Deviation.read(root: checkout).layer)
    }
    return nil
}

/// A layer's rank for the direction of an edge. Atoms and molecules are one layer, so an edge between them, in either
/// direction, is an edge within one layer.
internal func manifestLayerRank(_ layer: Rule_Model::Rule.Layer) -> Swift::Int {
    layer == .molecules ? Rule_Model::Rule.Layer.atoms.rawValue : layer.rawValue
}

private func manifestLayerName(_ layer: Rule_Model::Rule.Layer) -> Swift::String {
    layer == .atoms || layer == .molecules ? "atoms and molecules" : layer.name
}

internal func manifestUpwardLayerEdgeFindings(
    _ graph: ManifestGraph,
    layer: Rule_Model::Rule.Layer,
    root: Swift::String
) -> [(position: AbsolutePosition, message: Swift::String)] {
    graph.dependencies.compactMap { dependency in
        guard dependency.path == nil,
            let target = manifestStatedLayer(of: dependency.identity, root: root),
            target != .control,
            manifestLayerRank(target) > manifestLayerRank(layer)
        else { return nil }
        return (
            dependency.position,
            "[upward layer edge] [PACKAGE-LAYER-DIRECTION]: a package depends on its own layer and the layers below "
                + "it: atoms with molecules on atoms with molecules, standards on those and on standards, compositions "
                + "on every layer. A package of the \(manifestLayerName(layer)) layer must not depend on "
                + "`\(dependency.identity)`, which states the \(manifestLayerName(target)) layer in its "
                + "`.github/metadata.yaml`."
        )
    }
}
