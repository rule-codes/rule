public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `tagged unchecked with typed alternative` = Lint.Rule(
        id: "tagged unchecked with typed alternative",
        default: .warning,
        controls: [
            .init(
                id: "tagged unchecked with typed alternative unchecked construction",
                source: "let value = Tagged<Tag, Int>(_unchecked: 42)",
                path: "Sources/Raw Value Core/UncheckedConstruction.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "tagged unchecked with typed alternative computed value",
                source: "let value = Tagged<Tag, Int>(_unchecked: count + 1)",
                path: "Sources/Raw Value Core/ComputedConstruction.swift",
                expectation: .clean
            ),
            .init(
                id: "tagged unchecked with typed alternative literal construction",
                source: "let value: Tagged<Tag, Int> = 42",
                path: "Sources/Raw Value Core/LiteralConstruction.swift",
                expectation: .clean
            ),
            .init(
                id: "tagged unchecked with typed alternative test boundary",
                source: "@Test func construction() { _ = Tagged<Tag, Int>(_unchecked: 42) }",
                path: "Tests/Raw Value Tests/UncheckedConstruction.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: source.tree).flatMap { node in
                guard RawValueTaggedUncheckedVisitor.calleeIsTagged(node.calledExpression),
                    !RawValueTaggedUncheckedVisitor.isInsideExemptOperation(Syntax(node))
                else { return [Diagnostic.Record]() }
                return node.arguments.compactMap { argument -> Diagnostic.Record? in
                    guard let label = argument.label,
                        label.tokenKind == .identifier("_unchecked"),
                        RawValueTaggedUncheckedVisitor.isLiteral(argument.expression)
                    else { return nil }
                    return source.record(
                        at: argument,
                        severity: severity,
                        identifier: "tagged unchecked with typed alternative",
                        message: rawValueTaggedUncheckedMessage
                    )
                }
            }
        }
    )
}

@usableFromInline
internal let rawValueTaggedUncheckedMessage: Swift::String =
    "[tagged unchecked with typed alternative] [CONV-015]: "
    + "`Tagged<…>(_unchecked: …)` bypasses tagged' typed-init alternatives "
    + "(ExpressibleBy*Literal conformances in the Standard Library Integration target). "
    + "Prefer a literal-typed init when the underlying type's literal protocol fits; "
    + "reach for `_unchecked` only when the underlying value is already validated upstream "
    + "and a typed init is genuinely unavailable."

@usableFromInline
internal let rawValueTaggedUncheckedExemptOperations: [Swift::String: Swift::String] = [
    "map": "preserve-shape transform; closure output is opaque-by-construction",
    "retag": "phantom-tag swap; underlying validated upstream by Tagged construction invariant",
]

@usableFromInline
internal let rawValueTaggedUncheckedExemptAttributes: [Swift::String: Swift::String] = [
    "Test": "swift-testing test function; tests exercise the full API surface including _unchecked"
]

internal enum RawValueTaggedUncheckedVisitor {
    /// Only a literal has the typed alternative, `let x: Tagged<Tag, Int> = 42`; a computed value has none.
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
