public import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Readme {
    // UNFROZEN: the laws record is still being designed and will gain fields.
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
        var merged: [Swift.String: Swift.Set<Swift.String>] = [:]
        for function in functions { merged[function.name, default: []].formUnion(function.types) }
        self.init(
            functions: merged.keys.sorted().map { Function(name: $0, types: merged[$0] ?? []) },
            statements: statements.filter { !$0.isEmpty }
        )
    }

    public func covers(protocol name: Swift.String) -> Swift.Bool {
        let full = name.filter { $0 != "`" }
        return functions.contains { function in
            function.types.contains { $0 == full || full.hasSuffix("." + $0) }
        }
    }

    static func chains(_ tokens: [TokenSyntax]) -> Swift.Set<Swift.String> {
        var chains: Swift.Set<Swift.String> = []
        var chain: [Swift.String] = []
        var dotted = false
        for token in tokens {
            if token.tokenKind.isIdentifier || (dotted && token.tokenKind.isKeyword) {
                if !dotted, !chain.isEmpty {
                    chains.insert(chain.joined(separator: "."))
                    chain = []
                }
                chain.append(token.text.filter { $0 != "`" })
                dotted = false
            } else if token.tokenKind == .period, !chain.isEmpty {
                dotted = true
            } else {
                if !chain.isEmpty { chains.insert(chain.joined(separator: ".")) }
                chain = []
                dotted = false
            }
        }
        if !chain.isEmpty { chains.insert(chain.joined(separator: ".")) }
        return chains
    }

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

extension TokenKind {
    fileprivate var isIdentifier: Swift.Bool {
        if case .identifier = self { return true }
        return false
    }
}

extension TokenKind {
    fileprivate var isKeyword: Swift.Bool {
        if case .keyword = self { return true }
        return false
    }
}
