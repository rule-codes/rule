#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftParser
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `default trait` = Lint.Rule(.`default trait`) { source in
            manifestDefaultTraitSites(source, upstream: nil)
        }

        public static func `default trait`(upstream: Swift::Set<Swift::String>?) -> Lint.Rule {
            guard let upstream else { return .`default trait` }
            return Lint.Rule(.`default trait`(upstream: upstream)) { source in
                manifestDefaultTraitSites(source, upstream: upstream)
            }
        }
    }

    private func manifestDefaultTraitSites(
        _ source: borrowing Lint.Source.Parsed,
        upstream: Swift::Set<Swift::String>?
    ) -> [Lint.Rule.Site]? {
        guard manifestIsPackageManifest(source.file.name.id, path: source.path.underlying, text: source.tree.description) else { return nil }
        let visitor = ManifestDefaultTraitVisitor(tree: source.tree)
        let traits = upstream.map { $0.sorted().map { "\"\($0)\"" }.joined(separator: ", ") }
        return visitor.defaults.filter { upstream == nil || $0.traits != upstream }.map { declared in
            guard let traits else { return Lint.Rule.Site(at: declared.position) }
            return Lint.Rule.Site(at: declared.position, case: "fork", ["traits": traits])
        }
    }

    internal struct ManifestDefaultTraitVisitor {
        let defaults: [(position: AbsolutePosition, traits: Swift::Set<Swift::String>?)]

        init(tree: some SyntaxProtocol) {
            defaults = Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree).compactMap { node in
                guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                    member.declName.baseName.text == "default",
                    let enabled = node.arguments.first(where: { $0.label?.text == "enabledTraits" })
                else { return nil }
                return (node.positionAfterSkippingLeadingTrivia, Self.literals(enabled.expression))
            }
        }
    }

    extension ManifestDefaultTraitVisitor {

        private static func literals(_ expression: ExprSyntax) -> Swift::Set<Swift::String>? {
            guard let array = expression.as(ArrayExprSyntax.self) else { return nil }
            let texts = array.elements.compactMap {
                $0.expression.as(StringLiteralExprSyntax.self).flatMap(manifestStringLiteralText)
            }
            guard texts.count == array.elements.count else { return nil }
            return Swift::Set(texts)
        }
    }
#endif
