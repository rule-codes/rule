#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `throwing wrapper init` = Lint.Rule(.`throwing wrapper init`) { source in
            StructureThrowingWrapperInitVisitor().matches(in: source.tree)
        }
    }

    @usableFromInline
    internal let structureThrowingWrapperInitLaxTypeAllowlist: Swift::Set<Swift::String> = [
        "Int", "Int8", "Int16", "Int32", "Int64",
        "UInt", "UInt8", "UInt16", "UInt32", "UInt64",
        "Float", "Float16", "Float32", "Float64", "Float80", "Double",
        "Bool",
        "String", "Substring", "Character",
    ]

    internal struct StructureThrowingWrapperInitVisitor {}

    extension StructureThrowingWrapperInitVisitor {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(InitializerDeclSyntax.self, in: tree).compactMap(match)
        }

        private func match(_ node: InitializerDeclSyntax) -> Lint.Rule.Site? {
            guard node.signature.effectSpecifiers?.throwsClause != nil else {
                return nil
            }
            guard let body = node.body else { return nil }
            let statements = body.statements
            guard statements.count == 1 else { return nil }
            guard let only = statements.first?.item else { return nil }
            guard isBaseInitializerTryForward(Syntax(only)) else { return nil }
            if isInsideExtensionOnLaxType(Syntax(node)) {
                return nil
            }
            return Lint.Rule.Site(node.initKeyword)
        }

        private func isInsideExtensionOnLaxType(_ node: Syntax) -> Swift::Bool {
            var current: Syntax? = node.parent
            while let candidate = current {
                if let ext = candidate.as(ExtensionDeclSyntax.self) {
                    if let identifier = ext.extendedType.as(IdentifierTypeSyntax.self) {
                        return structureThrowingWrapperInitLaxTypeAllowlist.contains(
                            identifier.name.text
                        )
                    }
                    if let member = ext.extendedType.as(MemberTypeSyntax.self) {
                        return structureThrowingWrapperInitLaxTypeAllowlist.contains(member.name.text)
                    }
                    return false
                }
                if Lint.Scope.Declaration.type(candidate) != nil { return false }
                current = candidate.parent
            }
            return false
        }

        private func extractTryExpr(_ syntax: Syntax) -> TryExprSyntax? {
            if let tryExpr = syntax.as(TryExprSyntax.self) {
                return tryExpr
            }
            if let variableDecl = syntax.as(VariableDeclSyntax.self),
                variableDecl.bindings.count == 1,
                let binding = variableDecl.bindings.first,
                let initializer = binding.initializer,
                let tryExpr = initializer.value.as(TryExprSyntax.self)
            {
                return tryExpr
            }
            if let sequence = syntax.as(SequenceExprSyntax.self) {
                for element in sequence.elements {
                    if let tryExpr = element.as(TryExprSyntax.self) {
                        return tryExpr
                    }
                }
            }
            return nil
        }

        private func isBaseInitializerTryForward(_ syntax: Syntax) -> Swift::Bool {
            if let sequence = syntax.as(SequenceExprSyntax.self) {
                let elements = Array(sequence.elements)
                if elements.count == 3, elements[1].is(AssignmentExprSyntax.self) {
                    let sawTry =
                        elements[0].is(TryExprSyntax.self) || elements[2].is(TryExprSyntax.self)
                    guard sawTry else { return false }
                    let rhs = elements[2].as(TryExprSyntax.self)?.expression ?? elements[2]
                    return isConstructorCall(rhs)
                }
            }
            guard let tryExpr = extractTryExpr(syntax) else { return false }
            let inner = tryExpr.expression
            if let infix = inner.as(InfixOperatorExprSyntax.self),
                infix.operator.is(AssignmentExprSyntax.self)
            {
                return isConstructorCall(infix.rightOperand)
            }
            return isConstructorCall(inner)
        }

        private func isConstructorCall(_ expr: ExprSyntax) -> Swift::Bool {
            var current = expr
            if let tuple = current.as(TupleExprSyntax.self),
                tuple.elements.count == 1,
                let only = tuple.elements.first?.expression,
                tuple.elements.first?.label == nil
            {
                current = only
            }
            guard let call = current.as(FunctionCallExprSyntax.self) else { return false }
            return calleeIsConstructor(call.calledExpression)
        }

        private func calleeIsConstructor(_ expr: ExprSyntax) -> Swift::Bool {
            if let generic = expr.as(GenericSpecializationExprSyntax.self) {
                return calleeIsConstructor(generic.expression)
            }
            if let member = expr.as(MemberAccessExprSyntax.self) {
                if let base = member.base?.as(DeclReferenceExprSyntax.self),
                    ["self", "Self"].contains(base.baseName.text)
                {
                    return false
                }
                return member.declName.baseName.text == "init"
            }
            if let decl = expr.as(DeclReferenceExprSyntax.self) {
                if decl.baseName.text == "Self" { return false }
                guard let first = decl.baseName.text.first else { return false }
                return first.isUppercase
            }
            return false
        }
    }
#endif
