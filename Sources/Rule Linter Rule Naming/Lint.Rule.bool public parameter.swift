#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `bool public parameter` = Lint.Rule(.`bool public parameter`, suppression: .next) { source in
            Lint.Syntax.collect(DeclSyntax.self, in: source.tree)
                .flatMap(namingBoolParameterFlagged)
                .map { Lint.Rule.Site($0.firstName) }
        }
    }

    private func namingBoolParameterIsBoolType(_ type: TypeSyntax) -> Bool {
        var current = type
        while let optional = current.as(OptionalTypeSyntax.self) {
            current = optional.wrappedType
        }
        while let iuo = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
            current = iuo.wrappedType
        }
        while let attributed = current.as(AttributedTypeSyntax.self) {
            current = attributed.baseType
        }
        while let tuple = current.as(TupleTypeSyntax.self), tuple.elements.count == 1,
            let element = tuple.elements.first
        {
            current = element.type
        }
        if let identifier = current.as(IdentifierTypeSyntax.self) {
            return identifier.name.text == "Bool"
        }
        if let member = current.as(MemberTypeSyntax.self) {
            if member.name.text == "Bool",
                let baseIdentifier = member.baseType.as(IdentifierTypeSyntax.self),
                baseIdentifier.name.text == "Swift"
            {
                return true
            }
        }
        return false
    }

    private func namingBoolParameterFlagged(_ declaration: DeclSyntax) -> [FunctionParameterSyntax] {
        if let node = declaration.as(FunctionDeclSyntax.self) {
            guard Lint.Visibility.isDeclared(minimum: .public, in: node.modifiers, orExtensionAround: Syntax(node)) else { return [] }
            if Naming.Build.methods.contains(node.name.text), Naming.isInsideExtensionPattern(Syntax(node)) {
                return []
            }
            return node.signature.parameterClause.parameters.filter { namingBoolParameterIsBoolType($0.type) }
        }
        guard let node = declaration.as(InitializerDeclSyntax.self),
            Lint.Visibility.isDeclared(minimum: .public, in: node.modifiers, orExtensionAround: Syntax(node))
        else { return [] }
        let parameters = node.signature.parameterClause.parameters
        if parameters.count == 1,
            parameters.first?.firstName.text == "booleanLiteral",
            namingBoolParameterConformsToBooleanLiteral(Syntax(node))
        {
            return []
        }
        if parameters.count == 1,
            let only = parameters.first,
            only.firstName.tokenKind == .wildcard,
            namingBoolParameterIsBoolType(only.type)
        {
            return []
        }
        return parameters.filter { parameter in
            guard namingBoolParameterIsBoolType(parameter.type) else { return false }
            let internalName = Lint.Syntax.Identifier.unescaped(
                parameter.secondName?.text ?? parameter.firstName.text
            )
            return !namingBoolParameterAssignsSelf(node.body, parameter: internalName)
        }
    }

    private func namingBoolParameterAssignsSelf(
        _ body: CodeBlockSyntax?,
        parameter name: Swift::String
    ) -> Bool {
        guard let body else { return false }
        for item in body.statements {
            if let sequence = item.item.as(SequenceExprSyntax.self) {
                let elements = Array(sequence.elements)
                if elements.count == 3,
                    elements[1].is(AssignmentExprSyntax.self),
                    namingBoolParameterIsSelfMember(elements[0], named: name),
                    namingBoolParameterIsReference(elements[2], named: name)
                {
                    return true
                }
            }
            if let infix = item.item.as(InfixOperatorExprSyntax.self),
                infix.operator.is(AssignmentExprSyntax.self),
                namingBoolParameterIsSelfMember(infix.leftOperand, named: name),
                namingBoolParameterIsReference(infix.rightOperand, named: name)
            {
                return true
            }
        }
        return false
    }

    private func namingBoolParameterIsSelfMember(_ expr: ExprSyntax, named name: Swift::String) -> Bool {
        guard let member = expr.as(MemberAccessExprSyntax.self),
            Lint.Syntax.Identifier.unescaped(member.declName.baseName.text) == name,
            let base = member.base?.as(DeclReferenceExprSyntax.self),
            base.baseName.text == "self"
        else { return false }
        return true
    }

    private func namingBoolParameterIsReference(_ expr: ExprSyntax, named name: Swift::String) -> Bool {
        guard let reference = expr.as(DeclReferenceExprSyntax.self) else { return false }
        return Lint.Syntax.Identifier.unescaped(reference.baseName.text) == name
    }

    private func namingBoolParameterConformsToBooleanLiteral(_ node: Syntax) -> Bool {
        var current = node.parent
        while let candidate = current {
            guard let declaration = Lint.Scope.Declaration.implementation(candidate) else {
                current = candidate.parent
                continue
            }
            guard let clause = declaration.inheritanceClause else { return false }
            return clause.inheritedTypes.contains { inherited in
                var type = inherited.type
                while let attributed = type.as(AttributedTypeSyntax.self) { type = attributed.baseType }
                if let identifier = type.as(IdentifierTypeSyntax.self) {
                    return identifier.name.text == "ExpressibleByBooleanLiteral"
                }
                if let member = type.as(MemberTypeSyntax.self) {
                    return member.name.text == "ExpressibleByBooleanLiteral"
                        && member.baseType.as(IdentifierTypeSyntax.self)?.name.text == "Swift"
                }
                return false
            }
        }
        return false
    }
#endif
