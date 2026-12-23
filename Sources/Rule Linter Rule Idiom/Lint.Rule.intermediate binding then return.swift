#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `intermediate binding then return` = Lint.Rule(.`intermediate binding then return`) { source in
            Lint.Syntax.collect(CodeBlockItemListSyntax.self, in: source.tree).flatMap { node in
                idiomIntermediateBindings(in: node).map { Lint.Rule.Site($0.bindingSpecifier) }
            }
        }
    }

    private func idiomIntermediateBindings(in node: CodeBlockItemListSyntax) -> [VariableDeclSyntax] {
        let items = Array(node)
        var found: [VariableDeclSyntax] = []
        for i in items.indices.dropLast() {
            let first = items[i]
            let second = items[items.index(after: i)]
            guard let varDecl = first.item.as(VariableDeclSyntax.self) else { continue }
            guard case .keyword(.let) = varDecl.bindingSpecifier.tokenKind else { continue }
            guard varDecl.bindings.count == 1,
                let binding = varDecl.bindings.first,
                let pattern = binding.pattern.as(IdentifierPatternSyntax.self),
                binding.typeAnnotation == nil,
                binding.initializer != nil
            else { continue }
            guard let returnStmt = second.item.as(ReturnStmtSyntax.self) else { continue }
            guard let expression = returnStmt.expression else { continue }
            guard let reference = expression.as(DeclReferenceExprSyntax.self) else { continue }
            guard reference.baseName.text == pattern.identifier.text else { continue }
            found.append(varDecl)
        }
        return found
    }
#endif
