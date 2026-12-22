package import Rule
internal import SwiftParser
internal import SwiftSyntax

extension Rule.Coverage {
    package struct Unrecordable: Sendable {
        let spans: [ClosedRange<Position>]

        package init(source: Swift.String) {
            let tree = Parser.parse(source: source)
            let visitor = Visitor(converter: SourceLocationConverter(fileName: "", tree: tree))
            visitor.walk(tree)
            spans = visitor.spans
        }
    }
}

extension Rule.Coverage.Unrecordable {
    package func holds(line: Swift.Int, column: Swift.Int) -> Swift.Bool {
        spans.contains { $0.contains(Position(line: line, column: column)) }
    }
}

extension Rule.Coverage.Unrecordable {
    private final class Visitor: SyntaxVisitor {
        private static let messages = [
            "precondition": 1, "assert": 1, "preconditionFailure": 0, "assertionFailure": 0, "fatalError": 0,
        ]

        let converter: SourceLocationConverter
        var spans: [ClosedRange<Position>] = []

        init(converter: SourceLocationConverter) {
            self.converter = converter
            super.init(viewMode: .sourceAccurate)
        }

        private func leaveOut(_ node: some SyntaxProtocol) {
            let start = converter.location(for: node.positionAfterSkippingLeadingTrivia)
            let end = converter.location(for: node.endPositionBeforeTrailingTrivia)
            spans.append(Position(line: start.line, column: start.column)...Position(line: end.line, column: end.column))
        }

        private func never(_ type: TypeSyntax?) -> Swift.Bool {
            guard let type else { return false }
            return ["Never", "Swift.Never", "Swift::Never"].contains(type.trimmedDescription)
        }

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            let called =
                node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
                ?? node.calledExpression.as(MemberAccessExprSyntax.self).flatMap {
                    $0.base?.trimmedDescription == "Swift" ? $0.declName.baseName.text : nil
                }
            if let called, let index = Self.messages[called] {
                let arguments = Swift.Array(node.arguments)
                if arguments.indices.contains(index), arguments[index].label == nil {
                    leaveOut(arguments[index].expression)
                }
            }
            return .visitChildren
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            if never(node.signature.returnClause?.type), let body = node.body { leaveOut(body) }
            return .visitChildren
        }

        override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
            if never(node.returnClause.type), let accessors = node.accessorBlock { leaveOut(accessors) }
            return .visitChildren
        }

        override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
            for binding in node.bindings where never(binding.typeAnnotation?.type) {
                if let accessors = binding.accessorBlock { leaveOut(accessors) }
            }
            return .visitChildren
        }
    }
}
