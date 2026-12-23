#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `contract route` = Lint.Rule(.`contract route`) { source in
            Lint.Rule.productSites(source) { place in
                guard place.primary, place.shippedRoot, let root = Lint.Rule.Scope.File.root(of: source),
                    let product = Product.Remote(root: root, primary: place.target)
                else { return nil }
                let derived = ContractByHandVisitor.derived(root: root)
                return ProductContractVisitor.contracts(in: source.tree).filter { product.answers($0.name) }.flatMap {
                    contract -> [Lint.Rule.Site] in
                    guard !derived.contains(where: { $0 == contract.name || $0.hasSuffix("." + contract.name) }) else {
                        return []
                    }
                    let routed = product.routes(of: contract.name)
                    return contract.operations.filter { !routed.contains($0.name) }.map { operation in
                        Lint.Rule.Site(
                            at: operation.position,
                            here: "`\(contract.name).\(operation.name)` has no route in `\(place.target) API`, so "
                                + "`\(place.target) Remote` cannot send it; add its case to the router of `\(contract.name)`."
                        )
                    }
                }
            }
        }
    }

    extension Product {
        internal struct Remote {
            let remote: [SourceFileSyntax]
            let api: [SourceFileSyntax]

            init?(root: Swift::String, primary: Swift::String) {
                guard let sources = ManifestPackageSources.of(root: root),
                    let remote = sources.files[primary + " Remote"], !remote.isEmpty
                else { return nil }
                func parsed(_ paths: [Swift::String]) -> [SourceFileSyntax] {
                    paths.compactMap { Lint.Rule.Scope.File.text(at: root + "/" + $0) }.map { Parser.parse(source: $0) }
                }
                self.remote = parsed(remote)
                self.api = parsed(sources.files[primary + " API"] ?? [])
            }
        }
    }

    extension Product.Remote {

        func answers(_ contract: Swift::String) -> Swift::Bool {
            contract.hasSuffix("Client") || remote.contains { !ProductExtensionVisitor.extensions(of: contract, in: $0).isEmpty }
        }

        func routes(of contract: Swift::String) -> Swift::Set<Swift::String> {
            var routed: Swift::Set<Swift::String> = []
            for file in api {
                for node in ProductExtensionVisitor.extensions(of: contract, in: file) {
                    let routable =
                        node.inheritanceClause?.inheritedTypes.contains {
                            $0.type.trimmedDescription.hasSuffix("Routable")
                        } ?? false
                    guard routable else { continue }
                    for token in node.tokens(viewMode: .sourceAccurate) where token.text == "cases" {
                        guard token.nextToken(viewMode: .sourceAccurate)?.tokenKind == .period,
                            let name = token.nextToken(viewMode: .sourceAccurate)?.nextToken(viewMode: .sourceAccurate)
                        else { continue }
                        routed.insert(name.text)
                    }
                }
            }
            return routed
        }
    }
#endif
