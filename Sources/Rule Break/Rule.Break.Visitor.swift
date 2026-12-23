#if Command
    internal import Rule
    internal import Rule_Coverage
    internal import SwiftSyntax

    extension Rule.Break {
        final class Visitor: SyntaxVisitor {
            let file: Swift.String
            let converter: SourceLocationConverter
            var breaks: [Rule.Break] = []

            init(file: Swift.String, converter: SourceLocationConverter) {
                self.file = file
                self.converter = converter
                super.init(viewMode: .sourceAccurate)
            }

            override func visit(_: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
            override func visit(_: MacroExpansionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
            override func visit(_: AttributeSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
            override func visit(_: FunctionParameterClauseSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                Self.asserts.contains(Self.name(node)) ? .skipChildren : .visitChildren
            }

            override func visit(_ node: IfConfigClauseSyntax) -> SyntaxVisitorContinueKind {
                if let elements = node.elements { walk(elements) }
                return .skipChildren
            }

            override func visit(_ node: InfixOperatorExprSyntax) -> SyntaxVisitorContinueKind {
                if let sign = node.operator.as(BinaryOperatorExprSyntax.self)?.operator.text, let shifted = Self.shifted[sign] {
                    let (left, right) = (Self.span(node.leftOperand), Self.span(node.rightOperand))
                    add(
                        .comparison,
                        at: node,
                        change: "`\(Self.shown(node))`: \(sign) became \(shifted)",
                        pieces: [
                            .text("(\(Rule.Break.Switch.function)("), .number, .text(") ? "), .source(left), .text(" \(shifted) "), .source(right),
                            .text(" : "), .source(Self.span(node)), .text(")"),
                        ]
                    )
                }
                return .visitChildren
            }

            override func visit(_ node: ConditionElementSyntax) -> SyntaxVisitorContinueKind {
                if case .expression(let expression) = node.condition { negate(expression) }
                return .visitChildren
            }

            override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind {
                negate(node.condition)
                return .visitChildren
            }

            override func visit(_ node: TernaryExprSyntax) -> SyntaxVisitorContinueKind {
                negate(node.condition)
                return .visitChildren
            }

            override func visit(_ node: WhereClauseSyntax) -> SyntaxVisitorContinueKind {
                negate(node.condition)
                return .visitChildren
            }

            override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind {
                if let expression = node.expression, let fallback = Rule.Break.Owner(of: node)?.fallback(for: expression) {
                    add(
                        .result,
                        at: node,
                        change: "`\(Self.shown(node))` returned \(fallback)",
                        pieces: Self.leave(fallback) + [.source(Self.span(node))]
                    )
                }
                return .visitChildren
            }

            override func visit(_ node: CodeBlockItemSyntax) -> SyntaxVisitorContinueKind {
                guard let expression = Self.expression(node) else { return .visitChildren }
                if Self.call(expression) != nil, !node.isValue {
                    switch Rule.Break.Owner(of: node) {
                    case .hash?, nil: break

                    default:
                        add(
                            .call,
                            at: node.item,
                            change: "`\(Self.shown(node.item))` deleted",
                            pieces: [.text("if !\(Rule.Break.Switch.function)("), .number, .text(") { "), .source(Self.span(expression)), .text(" }")]
                        )
                    }
                }
                return .visitChildren
            }

            override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
                if let body = node.body { enter(Syntax(node), Syntax(body), body.leftBrace, body.statements) }
                return .visitChildren
            }

            override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
                if node.optionalMark != nil, let body = node.body { enter(Syntax(node), Syntax(body), body.leftBrace, body.statements) }
                return .visitChildren
            }

            override func visit(_ node: AccessorDeclSyntax) -> SyntaxVisitorContinueKind {
                if [.keyword(.get), .keyword(.set)].contains(node.accessorSpecifier.tokenKind), let body = node.body {
                    enter(Syntax(node), Syntax(body), body.leftBrace, body.statements)
                }
                return .visitChildren
            }

            override func visit(_ node: AccessorBlockSyntax) -> SyntaxVisitorContinueKind {
                if case .getter(let statements) = node.accessors { enter(Syntax(node), Syntax(node), node.leftBrace, statements) }
                return .visitChildren
            }
        }
    }

    extension Rule.Break.Visitor {
        static let shifted = ["<": "<=", "<=": "<", ">": ">=", ">=": ">", "==": "!=", "!=": "=="]

        static let traps: Swift.Set<Swift.String> = ["fatalError", "preconditionFailure"]

        static let asserts: Swift.Set<Swift.String> = ["assert", "assertionFailure"]

        static let speeds: Swift.Set<Swift.String> = ["reserveCapacity"]

        static func span(_ node: some SyntaxProtocol) -> Swift.Range<Swift.Int> {
            node.positionAfterSkippingLeadingTrivia.utf8Offset..<node.endPositionBeforeTrailingTrivia.utf8Offset
        }

        static func shown(_ node: some SyntaxProtocol) -> Swift.String {
            let text = node.trimmedDescription.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return text.count > 80 ? "\(text.prefix(80))…" : text
        }

        static func leave(_ value: Swift.String?) -> [Rule.Break.Piece] {
            [.text("if \(Rule.Break.Switch.function)("), .number, .text(") { return\(value.map { " \($0)" } ?? "") }; ")]
        }

        static func expression(_ item: CodeBlockItemSyntax) -> ExprSyntax? {
            switch item.item {
            case .expr(let expression): expression
            case .stmt(let statement): statement.as(ExpressionStmtSyntax.self)?.expression
            case .decl: nil
            }
        }

        static func call(_ expression: ExprSyntax) -> FunctionCallExprSyntax? {
            if let node = expression.as(TryExprSyntax.self) { return call(node.expression) }
            if let node = expression.as(AwaitExprSyntax.self) { return call(node.expression) }
            if let node = expression.as(OptionalChainingExprSyntax.self) { return call(node.expression) }
            guard let node = expression.as(FunctionCallExprSyntax.self) else { return nil }
            let isLeft = isTrap(node) || asserts.contains(name(node)) || speeds.contains(name(node)) || name(node) == "init"
            return isLeft ? nil : node
        }

        static func name(_ node: FunctionCallExprSyntax) -> Swift.String {
            node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                ?? node.calledExpression.trimmedDescription.split(separator: ":").last.map(Swift.String.init) ?? ""
        }

        static func isTrap(_ node: FunctionCallExprSyntax) -> Swift.Bool { traps.contains(name(node)) }

        static func isStatement(_ expression: ExprSyntax) -> Swift.Bool {
            if let call = expression.as(FunctionCallExprSyntax.self), isTrap(call) { return true }
            guard expression.is(IfExprSyntax.self) || expression.is(SwitchExprSyntax.self) else { return false }
            return returns(Syntax(expression))
        }

        static func returns(_ node: Syntax) -> Swift.Bool {
            if node.is(ReturnStmtSyntax.self) { return true }
            if node.is(ClosureExprSyntax.self) || node.is(FunctionDeclSyntax.self) { return false }
            return node.children(viewMode: .sourceAccurate).contains(where: returns)
        }

        func negate(_ expression: ExprSyntax) {
            guard !expression.is(BooleanLiteralExprSyntax.self) else { return }
            add(
                .condition,
                at: expression,
                change: "`\(Self.shown(expression))` negated",
                pieces: [.text("\(Rule.Break.Switch.function)("), .number, .text(", "), .source(Self.span(expression)), .text(")")]
            )
        }

        func enter(_ declaration: Syntax, _ body: Syntax, _ brace: TokenSyntax, _ statements: CodeBlockItemListSyntax) {
            guard let owner = Rule.Break.Owner(declared: declaration), let first = statements.first else { return }
            let only = statements.count == 1 ? Self.expression(first).flatMap { Self.isStatement($0) ? nil : $0 } : nil
            let inner = brace.endPositionBeforeTrailingTrivia.utf8Offset..<body.endPositionBeforeTrailingTrivia.utf8Offset
            let left: Swift.String?
            var rest: [Rule.Break.Piece] = [.source(inner)]
            switch owner {
            case .closure, .hash: return
            case .nothing: left = nil

            case .failable:
                left = "nil"

            case .value:
                guard let fallback = owner.fallback(for: only) else { return }
                left = fallback
                if let only {
                    let start = Self.span(only).lowerBound
                    rest = [.source(inner.lowerBound..<start), .text("return "), .source(start..<inner.upperBound)]
                    add(
                        .result,
                        at: only,
                        change: "`\(Self.shown(only))` returned \(fallback)",
                        pieces: Self.leave(fallback) + [.text("return "), .source(Self.span(only))]
                    )
                }
            }
            add(
                .body,
                at: body,
                change: "the whole body \(left.map { "returned \($0)" } ?? "deleted")",
                pieces: [.text("{ ")] + Self.leave(left) + rest
            )
        }

        func add(_ kind: Rule.Break.Kind, at node: some SyntaxProtocol, change: Swift.String, pieces: [Rule.Break.Piece]) {
            let start = converter.location(for: node.positionAfterSkippingLeadingTrivia)
            breaks.append(
                .init(
                    kind: kind,
                    file: file,
                    position: .init(line: start.line, column: start.column),
                    last: converter.location(for: node.endPositionBeforeTrailingTrivia).line,
                    change: change,
                    span: Self.span(node),
                    pieces: pieces
                )
            )
        }
    }
#endif
