#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal struct NamingModuleSelectorSpellingVisitor {
        let modules: Swift::Set<Swift::String>
        let shown: Swift::Set<Swift::String>
        var matches: [Lint.Rule.Site] = []
        var periods: [Swift::Int] = []
        var periodModules: [Swift::String] = []

        init(
            modules: Swift::Set<Swift::String>,
            shown: Swift::Set<Swift::String>,
            tree: SourceFileSyntax
        ) {
            self.modules = modules
            self.shown = shown
            Lint.Syntax.walk(in: tree) { node in
                if let found = spelling(node) {
                    matches.append(Lint.Rule.Site(at: found.position))
                    periods.append(found.period)
                    periodModules.append(found.module)
                }
                return .visitChildren
            }
        }
    }

    extension NamingModuleSelectorSpellingVisitor {
        private func spelling(
            _ node: Syntax
        ) -> (position: AbsolutePosition, period: Swift::Int, module: Swift::String)? {
            if let node = node.as(MemberTypeSyntax.self) {
                guard let base = node.baseType.as(IdentifierTypeSyntax.self),
                    base.moduleSelector == nil,
                    base.genericArgumentClause == nil,
                    modules.contains(base.name.text)
                else { return nil }
                return (
                    node.positionAfterSkippingLeadingTrivia,
                    node.period.positionAfterSkippingLeadingTrivia.utf8Offset,
                    base.name.text
                )
            }
            if let node = node.as(MemberAccessExprSyntax.self) {
                guard let base = node.base?.as(DeclReferenceExprSyntax.self),
                    base.moduleSelector == nil,
                    modules.contains(base.baseName.text),
                    shown.contains(base.baseName.text) || node.declName.baseName.text.first?.isUppercase != false
                else { return nil }
                return (
                    node.positionAfterSkippingLeadingTrivia,
                    node.period.positionAfterSkippingLeadingTrivia.utf8Offset,
                    base.baseName.text
                )
            }
            return nil
        }
    }
#endif
