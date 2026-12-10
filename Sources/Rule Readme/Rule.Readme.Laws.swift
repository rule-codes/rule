public import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Readme {
    public struct Laws: Sendable, Hashable {
        public let functions: [Function]
        public let statements: [Swift.String]

        public init(functions: [Function] = [], statements: [Swift.String] = []) {
            self.functions = functions
            self.statements = statements
        }
    }
}

extension Rule.Readme.Laws {
    public init(sources: [Swift.String]) {
        var functions: [Function] = []
        var statements: [Swift.String] = []
        for text in sources {
            let visitor = Visitor()
            visitor.walk(Parser.parse(source: text))
            functions += visitor.functions
            statements += visitor.statements
        }
        var seen: Swift.Set<Swift.String> = []
        self.init(
            functions: functions.sorted { $0.name < $1.name }.filter { seen.insert($0.name).inserted },
            statements: statements.filter { !$0.isEmpty }
        )
    }

    public func covers(protocol name: Swift.String) -> Swift.Bool {
        let last = Self.last(name)
        return functions.contains { $0.types.contains(last) }
    }

    static func last(_ name: Swift.String) -> Swift.String {
        Swift.String(name.split(separator: ".").last ?? Substring(name)).filter { $0 != "`" }
    }

    final class Visitor: SyntaxVisitor {
        var functions: [Function] = []
        var statements: [Swift.String] = []
        var scope: [Swift.String] = []

        init() {
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
            scope.append(node.extendedType.trimmedDescription)
            return .visitChildren
        }

        override func visitPost(_ node: ExtensionDeclSyntax) { scope.removeLast() }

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
            let result = node.signature.returnClause?.type.trimmedDescription ?? ""
            if isPublic, result.contains("Violation") {
                let labels = node.signature.parameterClause.parameters.map { "\($0.firstName.text):" }.joined()
                let name = (scope + ["\(node.name.text)(\(labels))"]).joined(separator: ".")
                var types: Swift.Set<Swift.String> = []
                var tokens = Swift.Array(node.signature.parameterClause.tokens(viewMode: .sourceAccurate))
                if let generic = node.genericParameterClause { tokens += generic.tokens(viewMode: .sourceAccurate) }
                if let clause = node.genericWhereClause { tokens += clause.tokens(viewMode: .sourceAccurate) }
                for token in tokens where token.tokenKind.isIdentifier {
                    types.insert(token.text.filter { $0 != "`" })
                }
                functions.append(Function(name: name, types: types))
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

extension TokenKind {
    fileprivate var isIdentifier: Swift.Bool {
        if case .identifier = self { return true }
        return false
    }
}
