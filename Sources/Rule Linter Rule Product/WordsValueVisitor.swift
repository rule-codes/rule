#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum WordsValueVisitor {
        struct Value {
            let name: Swift::String
            let words: Swift::String
            let position: AbsolutePosition
        }
    }

    extension WordsValueVisitor {
        static func crowded(in tree: SourceFileSyntax) -> [Value] {
            var values: [Value] = []
            var declares = false
            Lint.Syntax.walk(in: tree) { node in
                if let node = node.as(StructDeclSyntax.self), node.name.text == "Words" { declares = true }
                guard let variable = node.as(VariableDeclSyntax.self),
                    variable.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }),
                    let words = owner(of: Syntax(variable))
                else { return .visitChildren }
                for binding in variable.bindings {
                    guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier, isValue(binding, of: words)
                    else { continue }
                    values.append(Value(name: name.text, words: words, position: name.positionAfterSkippingLeadingTrivia))
                }
                return .visitChildren
            }
            return declares ? values : Array(values.dropFirst())
        }

        private static func owner(of variable: Syntax) -> Swift::String? {
            guard let block = variable.parent?.parent?.parent, let holder = block.parent else { return nil }
            let name: Swift::String
            if let node = holder.as(ExtensionDeclSyntax.self) {
                name = node.extendedType.trimmedDescription
            } else if let node = holder.as(StructDeclSyntax.self) {
                name = (Lint.Source.Index.owner(of: holder).map { $0 + "." } ?? "") + node.name.text
            } else {
                return nil
            }
            return name.hasSuffix(".Words") ? name : nil
        }

        private static func isValue(_ binding: PatternBindingSyntax, of words: Swift::String) -> Swift::Bool {
            if let initializer = binding.initializer?.value, isReference(initializer) { return false }
            if let body = binding.accessorBlock?.accessors.as(CodeBlockItemListSyntax.self), body.count == 1,
                let expression = body.first?.item.as(ExprSyntax.self), isReference(expression)
            {
                return false
            }
            if let annotated = binding.typeAnnotation?.type.trimmedDescription { return names(annotated, words) }
            guard let call = binding.initializer?.value.as(FunctionCallExprSyntax.self) else { return false }
            var callee = call.calledExpression.trimmedDescription
            if callee.hasSuffix(".init") { callee.removeLast(".init".count) }
            return names(callee, words)
        }

        private static func isReference(_ expression: ExprSyntax) -> Swift::Bool {
            expression.is(MemberAccessExprSyntax.self) || expression.is(DeclReferenceExprSyntax.self)
        }

        private static func names(_ written: Swift::String, _ words: Swift::String) -> Swift::Bool {
            written == "Self" || written == "Words" || words == written || words.hasSuffix("." + written) && written.hasSuffix(".Words")
        }
    }
#endif
