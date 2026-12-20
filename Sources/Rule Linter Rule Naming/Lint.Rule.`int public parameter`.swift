public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `int public parameter` = Lint.Rule(
        id: "int public parameter",
        default: .warning,
        controls: [
            .init(
                id: "int public parameter witnesses and source location",
                source: "public struct Count: ExpressibleByIntegerLiteral, RawRepresentable { public init(integerLiteral value: Int) {}; "
                    + "public init?(rawValue: Int) {}; public init?(exactly value: Int) {} }\n"
                    + "public func check(_ ok: Cardinal, line: Int = #line, column: Int = #column) {}\n"
                    + "public struct Decimal: FloatingPoint { public init(sign: FloatingPointSign, exponent: Int, significand: Decimal) {} }",
                path: "Sources/Naming Core/Witness.swift",
                expectation: .clean
            ),
            .init(
                id: "int public parameter public int",
                source: "public func read(count: Int) {}",
                path: "Sources/Naming Core/PublicInt.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "int public parameter internal int",
                source: "func read(count: Int) {}",
                path: "Sources/Naming Core/InternalInt.swift",
                expectation: .clean
            ),
            .init(
                id: "int public parameter cardinal",
                source: "public func read(count: Cardinal) {}",
                path: "Sources/Naming Core/Cardinal.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            return namingIntParameterFindings(in: source.tree).map { finding in
                Lint.Scope.record(
                    at: finding.position,
                    in: source,
                    severity: severity,
                    identifier: "int public parameter",
                    message: finding.message
                )
            }
        }
    )
}

private let namingIntParameterMessageParameter: Swift::String =
    "[int public parameter] [IMPL-010]: public function/initializer/subscript "
    + "signature has a bare `Int` parameter. Say what the number is: a count "
    + "takes `Cardinal` or `Index<T>.Count`; a position takes `Ordinal` or "
    + "`Index<T>`; a mathematical operand (the degree of a root, an exponent, "
    + "a sign, a factor) is generic over `BinaryInteger`. A count or a "
    + "position is never generic over `BinaryInteger`: that still accepts an "
    + "`Int`. Convert via a boundary overload internally: `Int(bitPattern:)` "
    + "lives in one place, once, forever (per [IMPL-010])."

private let namingIntParameterMessageReturn: Swift::String =
    "[int public parameter] [IMPL-010]: public function/subscript returns a "
    + "bare `Int`. Say what the number is: a count is a `Cardinal` or an "
    + "`Index<T>.Count`, a position an `Ordinal` or an `Index<T>`, so that "
    + "consumers see typed intent rather than a raw machine integer."

private let namingIntParameterWitnessLabels: Swift::Set<Swift::String> = [
    "integerLiteral", "rawValue", "exactly", "truncatingIfNeeded", "clamping", "bitPattern",
]

private let namingIntParameterWitnessSignatures: Swift::Set<[Swift::String]> = [
    ["sign", "exponent", "significand"]
]

private func namingIntParameterIsBareInt(_ type: TypeSyntax) -> Bool {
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
        return identifier.name.text == "Int"
    }
    if let member = current.as(MemberTypeSyntax.self) {
        if member.name.text == "Int",
            let baseIdentifier = member.baseType.as(IdentifierTypeSyntax.self),
            baseIdentifier.name.text == "Swift"
        {
            return true
        }
    }
    return false
}

private func namingIntParameterFindings(
    in tree: SourceFileSyntax
) -> [(position: AbsolutePosition, message: Swift::String)] {
    var findings: [(position: AbsolutePosition, message: Swift::String)] = []

    func checkParameters(_ parameters: FunctionParameterListSyntax) {
        for parameter in parameters {
            guard namingIntParameterIsBareInt(parameter.type) else { continue }
            if let macro = parameter.defaultValue?.value.as(MacroExpansionExprSyntax.self),
                ["line", "column"].contains(macro.macroName.text)
            {
                continue
            }
            findings.append((parameter.firstName.positionAfterSkippingLeadingTrivia, namingIntParameterMessageParameter))
        }
    }

    Lint.Syntax.walk(in: tree) { node in
        if let function = node.as(FunctionDeclSyntax.self) {
            guard Naming.hasPublicOrOpenEffective(node, modifiers: function.modifiers) else { return .visitChildren }
            if Naming.Build.methods.contains(function.name.text), Naming.isInsideExtensionPattern(node) {
                return .visitChildren
            }
            checkParameters(function.signature.parameterClause.parameters)
            if let returnClause = function.signature.returnClause, namingIntParameterIsBareInt(returnClause.type) {
                findings.append((returnClause.type.positionAfterSkippingLeadingTrivia, namingIntParameterMessageReturn))
            }
        } else if let initializer = node.as(InitializerDeclSyntax.self) {
            guard Naming.hasPublicOrOpenEffective(node, modifiers: initializer.modifiers) else { return .visitChildren }
            let parameters = initializer.signature.parameterClause.parameters
            if let first = parameters.first, namingIntParameterWitnessLabels.contains(first.firstName.text) {
                return .visitChildren
            }
            if namingIntParameterWitnessSignatures.contains(parameters.map(\.firstName.text)) {
                return .visitChildren
            }
            checkParameters(parameters)
        } else if let subscriptDecl = node.as(SubscriptDeclSyntax.self) {
            guard Naming.hasPublicOrOpenEffective(node, modifiers: subscriptDecl.modifiers) else { return .visitChildren }
            checkParameters(subscriptDecl.parameterClause.parameters)
            if namingIntParameterIsBareInt(subscriptDecl.returnClause.type) {
                findings.append(
                    (subscriptDecl.returnClause.type.positionAfterSkippingLeadingTrivia, namingIntParameterMessageReturn)
                )
            }
        }
        return .visitChildren
    }
    return findings
}
