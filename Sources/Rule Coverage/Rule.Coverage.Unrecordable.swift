#if Command
    package import Rule
    internal import SwiftParser
    internal import SwiftSyntax

    extension Rule.Coverage {
        package struct Unrecordable: Sendable {
            let spans: [(range: ClosedRange<Rule.Coverage.Position>, exception: Exception)]
            let operands: Swift.Set<Rule.Coverage.Position>

            package init(source: Swift.String) {
                let tree = Parser.parse(source: source)
                let visitor = Visitor(converter: SourceLocationConverter(fileName: "", tree: tree))
                visitor.walk(tree)
                spans = visitor.spans
                operands = visitor.operands
            }
        }
    }

    extension Rule.Coverage.Unrecordable {
        package func exception(line: Swift.Int, column: Swift.Int) -> Rule.Coverage.Exception? {
            spans.first { $0.range.contains(Rule.Coverage.Position(line: line, column: column)) }?.exception
        }

        package func exception(of function: Rule.Coverage.Function) -> Rule.Coverage.Exception? {
            if function.name.hasPrefix("implicit closure "),
                operands.contains(Rule.Coverage.Position(line: function.line, column: function.column))
            {
                return .operand
            }
            return exception(line: function.line, column: function.column)
        }
    }

    extension Rule.Coverage.Unrecordable {
        private final class Visitor: SyntaxVisitor {
            private static let messages = [
                "precondition": 1, "assert": 1, "preconditionFailure": 0, "assertionFailure": 0, "fatalError": 0,
            ]

            let converter: SourceLocationConverter
            var spans: [(range: ClosedRange<Rule.Coverage.Position>, exception: Rule.Coverage.Exception)] = []
            var operands: Swift.Set<Rule.Coverage.Position> = []

            init(converter: SourceLocationConverter) {
                self.converter = converter
                super.init(viewMode: .sourceAccurate)
            }

            private func leaveOut(_ node: some SyntaxProtocol, _ exception: Rule.Coverage.Exception) {
                let start = converter.location(for: node.positionAfterSkippingLeadingTrivia)
                let end = converter.location(for: node.endPositionBeforeTrailingTrivia)
                let (first, last) = (Rule.Coverage.Position(line: start.line, column: start.column), Rule.Coverage.Position(line: end.line, column: end.column))
                spans.append((first...last, exception))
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
                        leaveOut(arguments[index].expression, .trapMessage)
                    }
                }
                return .visitChildren
            }

            override func visit(_ node: BinaryOperatorExprSyntax) -> SyntaxVisitorContinueKind {
                if ["||", "&&", "??"].contains(node.operator.text), let next = node.operator.nextToken(viewMode: .sourceAccurate) {
                    let start = converter.location(for: next.positionAfterSkippingLeadingTrivia)
                    operands.insert(Rule.Coverage.Position(line: start.line, column: start.column))
                }
                return .visitChildren
            }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                if never(node.signature.returnClause?.type), let body = node.body { leaveOut(body, .returnsNever) }
                return .visitChildren
            }

            override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
                if never(node.returnClause.type), let accessors = node.accessorBlock { leaveOut(accessors, .returnsNever) }
                return .visitChildren
            }

            override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
                for binding in node.bindings where never(binding.typeAnnotation?.type) {
                    if let accessors = binding.accessorBlock { leaveOut(accessors, .returnsNever) }
                }
                return .visitChildren
            }
        }
    }
#endif
