internal import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Readme.Laws {
    final class Visitor: SyntaxVisitor {
        var functions: [Function] = []
        var statements: [Swift.String] = []
        var scope: [Swift.String] = []
        var clauses: [[TokenSyntax]] = []

        init() {
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            scope.append(node.extendedType.trimmedDescription)
            clauses.append(Swift.Array(node.extendedType.tokens(viewMode: .sourceAccurate)) + (node.genericWhereClause.map { Swift.Array($0.tokens(viewMode: .sourceAccurate)) } ?? []))
            return .visitChildren
        }

        override func visitPost(_ node: ExtensionDeclSyntax) {
            scope.removeLast()
            clauses.removeLast()
        }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            scope.append(node.name.text)
            return .visitChildren
        }

        override func visitPost(_ node: EnumDeclSyntax) { scope.removeLast() }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            scope.append(node.name.text)
            return .visitChildren
        }

        override func visitPost(_ node: StructDeclSyntax) { scope.removeLast() }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            let isPublic = node.modifiers.contains { $0.name.tokenKind == .keyword(.public) }
            let isStatic = node.modifiers.contains { $0.name.tokenKind == .keyword(.static) }
            let result = node.signature.returnClause?.type.trimmedDescription ?? ""
            let inLaws = scope.last.map { $0 == "Laws" || $0.hasSuffix(".Laws") } ?? false
            let violations = result.contains("Violation")
            let boolean = isStatic && inLaws && (result == "Bool" || result == "Swift.Bool")
            if isPublic, violations || boolean {
                let labels = node.signature.parameterClause.parameters.map { "\($0.firstName.text):" }.joined()
                let name = (scope + ["\(node.name.text)(\(labels))"]).joined(separator: ".")
                var tokens = Swift.Array(node.signature.parameterClause.tokens(viewMode: .sourceAccurate))
                if let generic = node.genericParameterClause { tokens += generic.tokens(viewMode: .sourceAccurate) }
                if let clause = node.genericWhereClause { tokens += clause.tokens(viewMode: .sourceAccurate) }
                if boolean { tokens += clauses.joined() }
                functions.append(Function(name: name, types: Rule.Readme.Laws.chains(tokens)))
                if boolean {
                    let words = node.signature.parameterClause.parameters.map(\.firstName.text).filter { $0 != "_" }
                    statements.append(([node.name.text] + words).joined(separator: " "))
                }
            }
            return .visitChildren
        }

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            let called =
                node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
                ?? node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
            if let called, ["expect", "attempt", "record"].contains(called), let first = node.arguments.first,
                first.label == nil, let text = Rule.Readme.Manifest.literal(first.expression)
            {
                statements.append(text)
            }
            for argument in node.arguments where argument.label?.text == "law" {
                if let text = Rule.Readme.Manifest.literal(argument.expression) { statements.append(text) }
            }
            return .visitChildren
        }
    }
}
