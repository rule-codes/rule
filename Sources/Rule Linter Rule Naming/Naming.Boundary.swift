internal import SwiftSyntax

extension Naming {
    /// The values a file hands straight to a C function. At the C boundary of a literal layer a typed value is
    /// unwrapped into the integer or pointer C takes, and a parameter keeps the C integer it is passed as:
    /// `WinSDK.listen(SOCKET(socket), backlog.rawValue)`, `Darwin.kill(process.rawValue, signal.rawValue)`.
    ///
    /// A call is a C call when it is qualified by a platform C module (`WinSDK.listen`, `Glibc.kill`), the modules
    /// `Naming.Mirror` knows; a package's own C target does not count. An argument is handed straight to it when it
    /// is the value itself, or the value converted to another type and nothing else: parentheses, `unsafe`, a type's
    /// conversion initializer (`SIZE_T(x)`, `mode_t(x)`, `Int32(bitPattern: x)`) and a pointer's
    /// `assumingMemoryBound(to:)`. Arithmetic, a comparison or any other call is not a conversion.
    internal enum Boundary {}
}

extension Naming.Boundary {
    /// The labels of the standard library's integer conversion initializers.
    internal static let labels: Swift::Set<Swift::String> = [
        "bitPattern", "truncatingIfNeeded", "clamping", "exactly",
    ]

    /// The tokens that the findings of a rule point at when a value is handed straight to a C function: the
    /// `rawValue` of an argument, the `assumingMemoryBound` that converts it, and the name of a parameter of the
    /// enclosing declaration that is passed itself.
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

    /// Whether a call is qualified by a platform C module: `WinSDK.listen(…)`.
    internal static func isC(_ call: FunctionCallExprSyntax) -> Swift::Bool {
        guard let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            let base = member.base?.as(DeclReferenceExprSyntax.self)
        else { return false }
        return Naming.Mirror.modules.contains(base.baseName.text)
    }

    /// Whether an expression names a type: `SIZE_T`, `WinSDK.DWORD`, `UnsafeMutablePointer<CChar>`, and C's own
    /// lower-case types, whose names end in `_t` (`mode_t`, `Darwin.pid_t`).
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

    /// The value an argument hands on, with the conversions around it: `length.rawValue` and the
    /// `assumingMemoryBound` of `SIZE_T(length.rawValue)` or `handle.rawValue.assumingMemoryBound(to: T.self)`.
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

    /// The parameter of the nearest enclosing function, initializer or subscript that is named `name`.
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

extension Naming.Boundary {
    /// The arguments of the C calls of a file.
    internal final class Finder: SyntaxVisitor {
        var tokens: [TokenSyntax] = []

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            guard Naming.Boundary.isC(node) else { return .visitChildren }
            for argument in node.arguments {
                let (value, conversions) = Naming.Boundary.core(of: argument.expression)
                if let access = value.as(MemberAccessExprSyntax.self), access.base != nil,
                    access.declName.baseName.text == "rawValue"
                {
                    tokens.append(access.declName.baseName)
                    tokens.append(contentsOf: conversions)
                } else if let reference = value.as(DeclReferenceExprSyntax.self),
                    let parameter = Naming.Boundary.parameter(named: reference.baseName.text, at: Syntax(node))
                {
                    tokens.append(parameter.firstName)
                }
            }
            return .visitChildren
        }
    }
}
