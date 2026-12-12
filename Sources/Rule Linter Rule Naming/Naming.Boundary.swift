internal import SwiftSyntax

extension Naming {
    internal enum Boundary {}
}

extension Naming.Boundary {
    internal static let labels: Swift::Set<Swift::String> = [
        "bitPattern", "truncatingIfNeeded", "clamping", "exactly",
    ]

    internal static func spans(
        in tree: SourceFileSyntax,
        converter: SourceLocationConverter
    ) -> [(start: SourceLocation, end: SourceLocation)] {
        let finder = Finder(viewMode: .sourceAccurate)
        finder.walk(tree)
        return finder.tokens.map { token in
            (
                converter.location(for: token.positionAfterSkippingLeadingTrivia),
                converter.location(for: token.endPositionBeforeTrailingTrivia)
            )
        }
    }

    internal static func isC(_ call: FunctionCallExprSyntax) -> Swift::Bool {
        guard let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            let base = member.base?.as(DeclReferenceExprSyntax.self)
        else { return false }
        return Naming.Mirror.modules.contains(base.baseName.text)
    }

    internal static func isType(_ expression: ExprSyntax) -> Swift::Bool {
        func isTypeName(_ name: Swift::String) -> Swift::Bool {
            (name.first?.isUppercase ?? false) || (name.count > 2 && name.hasSuffix("_t"))
        }
        if let reference = expression.as(DeclReferenceExprSyntax.self) {
            return isTypeName(reference.baseName.text)
        }
        if let member = expression.as(MemberAccessExprSyntax.self), member.base != nil {
            return isTypeName(member.declName.baseName.text)
        }
        if let generic = expression.as(GenericSpecializationExprSyntax.self) {
            return isType(generic.expression)
        }
        return false
    }

    internal static func core(of argument: ExprSyntax) -> (value: ExprSyntax, conversions: [TokenSyntax]) {
        var current = argument
        var conversions: [TokenSyntax] = []
        while true {
            if let tuple = current.as(TupleExprSyntax.self), tuple.elements.count == 1,
                let only = tuple.elements.first, only.label == nil
            {
                current = only.expression
                continue
            }
            if let unsafe = current.as(UnsafeExprSyntax.self) {
                current = unsafe.expression
                continue
            }
            if let call = current.as(FunctionCallExprSyntax.self), call.arguments.count == 1,
                call.trailingClosure == nil, let only = call.arguments.first
            {
                if isType(call.calledExpression),
                    only.label.map({ labels.contains($0.text) }) ?? true
                {
                    current = only.expression
                    continue
                }
                if let member = call.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base,
                    member.declName.baseName.text == "assumingMemoryBound", only.label?.text == "to"
                {
                    conversions.append(member.declName.baseName)
                    current = base
                    continue
                }
            }
            return (current, conversions)
        }
    }

    internal static func parameter(named name: Swift::String, at node: Syntax) -> FunctionParameterSyntax? {
        var current = node.parent
        while let candidate = current {
            var parameters: FunctionParameterListSyntax?
            if let function = candidate.as(FunctionDeclSyntax.self) {
                parameters = function.signature.parameterClause.parameters
            } else if let initializer = candidate.as(InitializerDeclSyntax.self) {
                parameters = initializer.signature.parameterClause.parameters
            } else if let subscriptDecl = candidate.as(SubscriptDeclSyntax.self) {
                parameters = subscriptDecl.parameterClause.parameters
            }
            if let parameters {
                return parameters.first { ($0.secondName ?? $0.firstName).text == name }
            }
            current = candidate.parent
        }
        return nil
    }
}
