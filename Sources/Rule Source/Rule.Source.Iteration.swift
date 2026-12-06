public import Rule_Model
internal import SwiftParser
internal import SwiftSyntax

extension Rule.Source {
    /// The rewrite of a statement `sequence.forEach { element in … }` as the loop
    /// `for element in sequence { … }`, which swift-format asks for
    /// (`ReplaceForEachWithForLoop`) and does not make itself.
    ///
    /// Only a call that is a statement of its own is rewritten, with one closure and nothing else: its parameters
    /// become the loop's pattern, `$0` becomes a name the closure does not use, and a `return` of the closure
    /// becomes `continue`. A call is left as it is when the rewrite could change what the code means or would not
    /// parse: an optional chain, `await`, a capture list or typed parameters, `$1`, a `return` with a value or
    /// inside a loop of the closure, or a `swift-format-ignore` comment before it. A file that says a program writes
    /// it is not touched.
    public enum Iteration {}
}

extension Rule.Source.Iteration {
    /// `text` with each such call rewritten, or `nil` when no call is or the result would not parse.
    public static func rewritten(_ text: Swift.String) -> Swift.String? {
        guard !text.hasPrefix("// swift-format-ignore-file") else { return nil }
        let tree = Parser.parse(source: text)
        guard !tree.hasError else { return nil }
        let rewriter = Rewriter(viewMode: .sourceAccurate)
        let result = rewriter.visit(tree)
        guard rewriter.changed else { return nil }
        let output = result.description
        guard !Parser.parse(source: output).hasError else { return nil }
        return output
    }
}

extension Rule.Source.Iteration {
    private final class Rewriter: SyntaxRewriter {
        var changed = false

        override func visit(_ node: CodeBlockItemSyntax) -> CodeBlockItemSyntax {
            let visited = super.visit(node)
            guard case .expr(let expression) = visited.item,
                let loop = Rule.Source.Iteration.loop(for: expression)
            else { return visited }
            changed = true
            return visited.with(\.item, .stmt(StmtSyntax(loop)))
        }
    }

    /// The loop that does what `expression` does, when it is a `forEach` call the rewrite takes.
    private static func loop(for expression: ExprSyntax) -> ForStmtSyntax? {
        var call = expression.as(FunctionCallExprSyntax.self)
        var dropped: Trivia = []
        if call == nil, let attempt = expression.as(TryExprSyntax.self), attempt.questionOrExclamationMark == nil {
            call = attempt.expression.as(FunctionCallExprSyntax.self)
            dropped = attempt.tryKeyword.leadingTrivia
        }
        guard let call,
            let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            member.declName.baseName.text == "forEach", member.declName.argumentNames == nil,
            let base = member.base,
            call.arguments.isEmpty, call.leftParen == nil, call.additionalTrailingClosures.isEmpty,
            let closure = call.trailingClosure
        else { return nil }
        let leading = dropped.isEmpty ? expression.leadingTrivia : dropped
        if leading.contains(where: { piece in
            switch piece {
            case .lineComment(let text), .blockComment(let text): return text.contains("swift-format-ignore")
            default: return false
            }
        }) {
            return nil
        }
        // A `try` stays where the sequence itself may throw; it is dropped where only the closure's calls could.
        if expression.is(TryExprSyntax.self), Calls(viewMode: .sourceAccurate).found(in: Syntax(base)) {
            return nil
        }
        guard !Chains(viewMode: .sourceAccurate).found(in: Syntax(base)) else { return nil }

        let statements = closure.statements
        var pattern: Swift.String
        var body = statements
        if let signature = closure.signature {
            guard signature.capture == nil, signature.attributes.isEmpty, signature.effectSpecifiers == nil,
                signature.returnClause == nil, let parameters = signature.parameterClause
            else { return nil }
            var names: [Swift.String] = []
            switch parameters {
            case .simpleInput(let list):
                names = list.map(\.name.text)
            case .parameterClause(let clause):
                for parameter in clause.parameters {
                    guard parameter.type == nil, parameter.secondName == nil, parameter.ellipsis == nil else {
                        return nil
                    }
                    names.append(parameter.firstName.text)
                }
            }
            guard !names.isEmpty else { return nil }
            pattern = names.count == 1 ? names[0] : "(" + names.joined(separator: ", ") + ")"
            guard !Anonymous(viewMode: .sourceAccurate).found(in: Syntax(statements), names: ["$0", "$1"]) else {
                return nil
            }
        } else {
            let anonymous = Anonymous(viewMode: .sourceAccurate)
            guard !anonymous.found(in: Syntax(statements), names: ["$1", "$2"]) else { return nil }
            if anonymous.found(in: Syntax(statements), names: ["$0"]) {
                let used = Identifiers(viewMode: .sourceAccurate).all(in: Syntax(statements))
                guard let name = ["element", "item", "value"].first(where: { !used.contains($0) }) else { return nil }
                pattern = name
                body = Renamer(name: name).rewrite(Syntax(statements)).as(CodeBlockItemListSyntax.self) ?? statements
            } else {
                pattern = "_"
            }
        }
        let returns = Returns(viewMode: .sourceAccurate)
        returns.walk(Syntax(body))
        guard returns.refused == false else { return nil }
        body = Continuer().rewrite(Syntax(body)).as(CodeBlockItemListSyntax.self) ?? body

        var sequence = base.trimmed.description
        if sequence.contains("{") { sequence = "(" + sequence + ")" }
        var opening = closure.leftBrace
        if closure.signature != nil, body.first?.leadingTrivia.contains(where: \.isNewline) == true {
            opening = opening.with(\.trailingTrivia, [])
        }
        let block = "{" + opening.trailingTrivia.description + body.description + closure.rightBrace.description
        let text = "for \(pattern) in \(sequence) " + block
        guard let statement = Parser.parse(source: text).statements.first?.item.as(StmtSyntax.self),
            let loop = statement.as(ForStmtSyntax.self)
        else { return nil }
        return loop.with(\.leadingTrivia, leading).with(\.trailingTrivia, expression.trailingTrivia)
    }
}

extension Rule.Source.Iteration {
    /// Whether a function call or a subscript is in the syntax.
    private final class Calls: SyntaxVisitor {
        var seen = false
        func found(in node: Syntax) -> Swift.Bool {
            walk(node)
            return seen
        }
        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            seen = true
            return .skipChildren
        }
        override func visit(_ node: SubscriptCallExprSyntax) -> SyntaxVisitorContinueKind {
            seen = true
            return .skipChildren
        }
    }

    /// Whether an optional chain is in the syntax.
    private final class Chains: SyntaxVisitor {
        var seen = false
        func found(in node: Syntax) -> Swift.Bool {
            walk(node)
            return seen
        }
        override func visit(_ node: OptionalChainingExprSyntax) -> SyntaxVisitorContinueKind {
            seen = true
            return .skipChildren
        }
    }

    /// Whether one of `names`, as closure arguments of the closure itself, is used; a nested closure's are its own.
    private final class Anonymous: SyntaxVisitor {
        var names: Swift.Set<Swift.String> = []
        var seen = false
        func found(in node: Syntax, names: Swift.Set<Swift.String>) -> Swift.Bool {
            self.names = names
            seen = false
            walk(node)
            return seen
        }
        override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
        override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
            if names.contains(node.baseName.text) { seen = true }
            return .skipChildren
        }
    }

    /// Every identifier the syntax names.
    private final class Identifiers: SyntaxVisitor {
        var names: Swift.Set<Swift.String> = []
        func all(in node: Syntax) -> Swift.Set<Swift.String> {
            walk(node)
            return names
        }
        override func visit(_ token: TokenSyntax) -> SyntaxVisitorContinueKind {
            if case .identifier(let text) = token.tokenKind { names.insert(text) }
            return .visitChildren
        }
    }

    /// `$0` of the closure itself renamed `name`.
    private final class Renamer: SyntaxRewriter {
        let name: Swift.String
        init(name: Swift.String) {
            self.name = name
            super.init(viewMode: .sourceAccurate)
        }
        override func visit(_ node: ClosureExprSyntax) -> ExprSyntax { ExprSyntax(node) }
        override func visit(_ node: DeclReferenceExprSyntax) -> ExprSyntax {
            guard node.baseName.text == "$0" else { return ExprSyntax(node) }
            return ExprSyntax(node.with(\.baseName, node.baseName.with(\.tokenKind, .identifier(name))))
        }
    }

    /// Whether a `return` of the closure cannot become `continue`: it has a value, or it is inside a loop of the
    /// closure, where `continue` would go on with that loop.
    private final class Returns: SyntaxVisitor {
        var refused = false
        var loops = 0
        override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
        override func visit(_ node: AccessorBlockSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
        override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
            loops += 1
            return .visitChildren
        }
        override func visitPost(_ node: ForStmtSyntax) { loops -= 1 }
        override func visit(_ node: WhileStmtSyntax) -> SyntaxVisitorContinueKind {
            loops += 1
            return .visitChildren
        }
        override func visitPost(_ node: WhileStmtSyntax) { loops -= 1 }
        override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind {
            loops += 1
            return .visitChildren
        }
        override func visitPost(_ node: RepeatStmtSyntax) { loops -= 1 }
        override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind {
            if node.expression != nil || loops > 0 { refused = true }
            return .skipChildren
        }
    }

    /// Each `return` of the closure as `continue`.
    private final class Continuer: SyntaxRewriter {
        init() { super.init(viewMode: .sourceAccurate) }
        override func visit(_ node: ClosureExprSyntax) -> ExprSyntax { ExprSyntax(node) }
        override func visit(_ node: FunctionDeclSyntax) -> DeclSyntax { DeclSyntax(node) }
        override func visit(_ node: AccessorBlockSyntax) -> AccessorBlockSyntax { node }
        override func visit(_ node: ReturnStmtSyntax) -> StmtSyntax {
            let keyword = TokenSyntax.keyword(.continue)
                .with(\.leadingTrivia, node.returnKeyword.leadingTrivia)
                .with(\.trailingTrivia, node.returnKeyword.trailingTrivia)
            return StmtSyntax(ContinueStmtSyntax(continueKeyword: keyword))
        }
    }
}
