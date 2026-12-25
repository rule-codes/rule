#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `concept parallel` = Lint.Rule(
            .`concept parallel`
        ) { source in
            guard let target = Rule::Rule.Concept.target(of: source.address) else { return [] }
            var sites: [(position: AbsolutePosition, name: Swift::String, owner: Swift::String)] =
                Lint.Syntax.collect(DeclReferenceExprSyntax.self, in: source.tree).compactMap { node in
                    let name = node.baseName.text
                    guard let owner = Rule::Rule.Concept.functions[name], owner != target else { return nil }
                    return (node.positionAfterSkippingLeadingTrivia, name, owner)
                }
            for statement in source.tree.statements {
                guard let name = conceptParallelTypeName(statement.item), let owner = Rule::Rule.Concept.types[name], owner != target
                else { continue }
                sites.append((statement.positionAfterSkippingLeadingTrivia, name, owner))
            }
            return sites.map { site in
                Lint.Rule.Site(at: site.position, case: "parallel", ["name": site.name, "owner": site.owner])
            }
        }
    }

    private func conceptParallelTypeName(_ item: CodeBlockItemSyntax.Item) -> Swift::String? {
        guard let declaration = item.as(DeclSyntax.self) else { return nil }
        return Lint.Scope.Declaration.nominal(declaration)?.name.text
    }
#endif
