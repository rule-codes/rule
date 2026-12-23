#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `tagged unchecked with typed alternative` = Lint.Rule(.`tagged unchecked with typed alternative`) { source in
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree).flatMap { node in
                guard `Raw Value Tagged Unchecked Visitor`.calleeIsTagged(node.calledExpression),
                    !`Raw Value Tagged Unchecked Visitor`.isInsideExemptOperation(Syntax(node))
                else { return [Lint.Rule.Site]() }
                return node.arguments.compactMap { argument -> Lint.Rule.Site? in
                    guard let label = argument.label,
                        label.tokenKind == .identifier("_unchecked"),
                        `Raw Value Tagged Unchecked Visitor`.isLiteral(argument.expression)
                    else { return nil }
                    return Lint.Rule.Site(argument)
                }
            }
        }
    }

    @usableFromInline
    internal let rawValueTaggedUncheckedExemptOperations: [Swift::String: Swift::String] = [
        "map": "preserve-shape transform; closure output is opaque-by-construction",
        "retag": "phantom-tag swap; underlying validated upstream by Tagged construction invariant",
    ]

    @usableFromInline
    internal let rawValueTaggedUncheckedExemptAttributes: [Swift::String: Swift::String] = [
        "Test": "swift-testing test function; tests exercise the full API surface including _unchecked"
    ]

    internal enum `Raw Value Tagged Unchecked Visitor` {
    }

    extension `Raw Value Tagged Unchecked Visitor` {
        static func isLiteral(_ expression: ExprSyntax) -> Swift::Bool {
            if let prefix = expression.as(PrefixOperatorExprSyntax.self) { return isLiteral(prefix.expression) }
            return expression.is(IntegerLiteralExprSyntax.self) || expression.is(FloatLiteralExprSyntax.self)
                || expression.is(StringLiteralExprSyntax.self) || expression.is(BooleanLiteralExprSyntax.self)
                || expression.is(ArrayExprSyntax.self) || expression.is(DictionaryExprSyntax.self)
        }

        static func isInsideExemptOperation(_ node: Syntax) -> Swift::Bool {
            var current: Syntax? = node.parent
            while let candidate = current {
                if let fn = candidate.as(FunctionDeclSyntax.self) {
                    if rawValueTaggedUncheckedExemptOperations[fn.name.text] != nil {
                        return true
                    }
                    if Self.hasExemptAttribute(fn.attributes) {
                        return true
                    }
                    return false
                }
                current = candidate.parent
            }
            return false
        }

        private static func hasExemptAttribute(_ attributes: AttributeListSyntax) -> Swift::Bool {
            for element in attributes {
                guard case .attribute(let attribute) = element else { continue }
                let name: Swift::String
                if let ident = attribute.attributeName.as(IdentifierTypeSyntax.self) {
                    name = ident.name.text
                } else if let member = attribute.attributeName.as(MemberTypeSyntax.self) {
                    name = member.name.text
                } else {
                    continue
                }
                if rawValueTaggedUncheckedExemptAttributes[name] != nil {
                    return true
                }
            }
            return false
        }

        static func calleeIsTagged(_ expression: ExprSyntax) -> Bool {
            if let decl = expression.as(DeclReferenceExprSyntax.self) {
                return decl.baseName.text == "Tagged"
            }
            if let generic = expression.as(GenericSpecializationExprSyntax.self) {
                return calleeIsTagged(generic.expression)
            }
            if let member = expression.as(MemberAccessExprSyntax.self) {
                if member.declName.baseName.text == "Tagged" {
                    return true
                }
                if member.declName.baseName.text == "init", let base = member.base {
                    return calleeIsTagged(base)
                }
            }
            return false
        }
    }
#endif
