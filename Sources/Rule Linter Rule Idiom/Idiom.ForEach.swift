public import Lint
internal import SwiftParser
internal import SwiftSyntax

extension Lint.Rule {
    public static let `standard sequence forEach` = Lint.Rule(
        id: "standard sequence forEach",
        default: .warning,
        controls: [
            .init(
                id: "standard sequence forEach range",
                source: "func scan(count: Int) { (0..<count).forEach { use($0) } }",
                path: "Sources/Idiom Core/RangeForEach.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "standard sequence forEach zip",
                source: "func scan(a: [Int], b: [Int]) { zip(a, b).forEach { x, y in use(x, y) } }",
                path: "Sources/Idiom Core/ZipForEach.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "standard sequence forEach own container",
                source: "func scan(header: Header) { header.bitmap.ones.forEach { use($0) } }",
                path: "Sources/Idiom Core/OwnForEach.swift",
                expectation: .clean
            ),
            .init(
                id: "standard sequence forEach loop",
                source: "func scan(count: Int) { for index in 0..<count { use(index) } }",
                path: "Sources/Idiom Core/RangeLoop.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let visitor = IdiomSequenceForEachVisitor(
                source: source.file,
                severity: severity,
                converter: source.converter
            )
            visitor.walk(source.tree)
            return visitor.matches
        },
        repair: { source in
            guard let rewritten = Idiom.ForEach.rewritten(source.tree.description) else { return .unchanged }
            return .edits([.rewrite(path: source.path, contents: rewritten)])
        }
    )
}

@usableFromInline
internal let idiomSequenceForEachMessage: Swift::String =
    "[standard sequence forEach]: `forEach` over a sequence of the standard library (a range, a literal, `zip`, "
    + "`stride`, `enumerated()` and their chains) is a `for` loop: write `for element in sequence { … }`. A call "
    + "to a `forEach` the fleet declares, on a borrowed, noncopyable or non-escapable container, is not reported."

internal func idiomStandardSequence(_ expression: ExprSyntax) -> Swift::Bool {
    if let tuple = expression.as(TupleExprSyntax.self), tuple.elements.count == 1,
        let only = tuple.elements.first, only.label == nil
    {
        return idiomStandardSequence(only.expression)
    }
    if expression.is(ArrayExprSyntax.self) || expression.is(DictionaryExprSyntax.self)
        || expression.is(StringLiteralExprSyntax.self)
    {
        return true
    }
    if let sequence = expression.as(SequenceExprSyntax.self) {
        let elements = Swift::Array(sequence.elements)
        if elements.count == 3, let binary = elements[1].as(BinaryOperatorExprSyntax.self) {
            return ["..<", "..."].contains(binary.operator.text)
        }
        return false
    }
    if let infix = expression.as(InfixOperatorExprSyntax.self),
        let binary = infix.operator.as(BinaryOperatorExprSyntax.self)
    {
        return ["..<", "..."].contains(binary.operator.text)
    }
    if let call = expression.as(FunctionCallExprSyntax.self) {
        if let function = call.calledExpression.as(DeclReferenceExprSyntax.self) {
            return ["zip", "stride"].contains(function.baseName.text)
        }
        guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base else {
            return false
        }
        let name = member.declName.baseName.text
        if name == "enumerated" { return true }
        return idiomStandardChain.contains(name) && idiomStandardSequence(base)
    }
    if let member = expression.as(MemberAccessExprSyntax.self), let base = member.base {
        return idiomStandardChain.contains(member.declName.baseName.text) && idiomStandardSequence(base)
    }
    return false
}

internal func idiomLiteralElements(_ expression: ExprSyntax) -> Swift::Bool {
    if let tuple = expression.as(TupleExprSyntax.self), tuple.elements.count == 1,
        let only = tuple.elements.first, only.label == nil
    {
        return idiomLiteralElements(only.expression)
    }
    if let array = expression.as(ArrayExprSyntax.self) {
        return array.elements.allSatisfy { idiomLiteral($0.expression) }
    }
    if let dictionary = expression.as(DictionaryExprSyntax.self) {
        guard case .elements(let elements) = dictionary.content else { return true }
        return elements.allSatisfy { idiomLiteral($0.key) } || elements.allSatisfy { idiomLiteral($0.value) }
    }
    if let sequence = expression.as(SequenceExprSyntax.self) {
        let elements = Swift::Array(sequence.elements)
        return elements.count == 3 && idiomLiteral(elements[0]) && idiomLiteral(elements[2])
    }
    if let infix = expression.as(InfixOperatorExprSyntax.self) {
        return idiomLiteral(infix.leftOperand) && idiomLiteral(infix.rightOperand)
    }
    if let call = expression.as(FunctionCallExprSyntax.self) {
        if let function = call.calledExpression.as(DeclReferenceExprSyntax.self) {
            switch function.baseName.text {
            case "zip": return call.arguments.contains { idiomLiteralElements($0.expression) }
            case "stride": return call.arguments.allSatisfy { idiomLiteral($0.expression) }
            default: return false
            }
        }
        guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base else {
            return false
        }
        return idiomLiteralElements(base)
    }
    if let member = expression.as(MemberAccessExprSyntax.self), let base = member.base {
        return idiomLiteralElements(base)
    }
    return false
}

internal func idiomLiteral(_ expression: ExprSyntax) -> Swift::Bool {
    if expression.is(IntegerLiteralExprSyntax.self) || expression.is(FloatLiteralExprSyntax.self)
        || expression.is(BooleanLiteralExprSyntax.self) || expression.is(NilLiteralExprSyntax.self)
        || expression.is(StringLiteralExprSyntax.self)
    {
        return true
    }
    if let member = expression.as(MemberAccessExprSyntax.self) { return member.base == nil }
    if let call = expression.as(FunctionCallExprSyntax.self),
        let member = call.calledExpression.as(MemberAccessExprSyntax.self)
    {
        return member.base == nil
    }
    if let prefix = expression.as(PrefixOperatorExprSyntax.self) { return idiomLiteral(prefix.expression) }
    if let tuple = expression.as(TupleExprSyntax.self) {
        return tuple.elements.allSatisfy { idiomLiteral($0.expression) }
    }
    if let array = expression.as(ArrayExprSyntax.self) {
        return array.elements.allSatisfy { idiomLiteral($0.expression) }
    }
    if let dictionary = expression.as(DictionaryExprSyntax.self) {
        guard case .elements(let elements) = dictionary.content else { return true }
        return elements.allSatisfy { idiomLiteral($0.key) && idiomLiteral($0.value) }
    }
    return false
}

private let idiomStandardChain: Swift::Set<Swift::String> = [
    "reversed", "map", "filter", "compactMap", "flatMap", "sorted", "shuffled", "prefix", "suffix", "dropFirst",
    "dropLast", "lazy", "indices", "keys", "values", "joined", "split", "enumerated",
]

internal final class IdiomSequenceForEachVisitor: SyntaxVisitor {
    let source: Source.File
    let severity: Diagnostic.Severity
    let converter: SourceLocationConverter
    var matches: [Diagnostic.Record] = []

    init(source: Source.File, severity: Diagnostic.Severity, converter: SourceLocationConverter) {
        self.source = source
        self.severity = severity
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: CodeBlockItemSyntax) -> SyntaxVisitorContinueKind {
        guard case .expr(let expression) = node.item, Idiom.ForEach.loop(for: expression) != nil else {
            return .visitChildren
        }
        let location = converter.location(for: expression.positionAfterSkippingLeadingTrivia)
        matches.append(
            Diagnostic.Record(
                location: Source.Location(
                    fileID: source.name.id,
                    filePath: source.name.path,
                    line: Text.Line.Number(UInt(location.line)),
                    column: Text.Line.Column(_unchecked: Cardinal(UInt(location.column)))
                ),
                severity: severity,
                identifier: "standard sequence forEach",
                message: idiomSequenceForEachMessage
            )
        )
        return .visitChildren
    }
}

extension Idiom {
    internal enum ForEach {}
}

extension Idiom.ForEach {
    static func rewritten(_ text: Swift::String) -> Swift::String? {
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

extension Idiom.ForEach {
    private final class Rewriter: SyntaxRewriter {
        var changed = false

        override func visit(_ node: CodeBlockItemSyntax) -> CodeBlockItemSyntax {
            let visited = super.visit(node)
            guard case .expr(let expression) = visited.item,
                let loop = Idiom.ForEach.loop(for: expression, literals: false)
            else { return visited }
            changed = true
            return visited.with(\.item, .stmt(StmtSyntax(loop)))
        }
    }

    static func loop(for expression: ExprSyntax, literals: Swift::Bool = true) -> ForStmtSyntax? {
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
        if expression.is(TryExprSyntax.self), Calls(viewMode: .sourceAccurate).found(in: Syntax(base)) {
            return nil
        }
        guard !Chains(viewMode: .sourceAccurate).found(in: Syntax(base)) else { return nil }
        guard idiomStandardSequence(base), literals || !idiomLiteralElements(base) else { return nil }

        let statements = closure.statements
        var pattern: Swift::String
        var body = statements
        if let signature = closure.signature {
            guard signature.capture == nil, signature.attributes.isEmpty, signature.effectSpecifiers == nil,
                signature.returnClause == nil, let parameters = signature.parameterClause
            else { return nil }
            var names: [Swift::String] = []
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

        var unwrapped = base
        if let tuple = base.as(TupleExprSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first,
            only.label == nil
        {
            unwrapped = only.expression
        }
        var sequence = unwrapped.trimmed.description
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

extension Idiom.ForEach {
    private final class Calls: SyntaxVisitor {
        var seen = false
        func found(in node: Syntax) -> Swift::Bool {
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

    private final class Chains: SyntaxVisitor {
        var seen = false
        func found(in node: Syntax) -> Swift::Bool {
            walk(node)
            return seen
        }
        override func visit(_ node: OptionalChainingExprSyntax) -> SyntaxVisitorContinueKind {
            seen = true
            return .skipChildren
        }
    }

    private final class Anonymous: SyntaxVisitor {
        var names: Swift::Set<Swift::String> = []
        var seen = false
        func found(in node: Syntax, names: Swift::Set<Swift::String>) -> Swift::Bool {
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

    private final class Identifiers: SyntaxVisitor {
        var names: Swift::Set<Swift::String> = []
        func all(in node: Syntax) -> Swift::Set<Swift::String> {
            walk(node)
            return names
        }
        override func visit(_ token: TokenSyntax) -> SyntaxVisitorContinueKind {
            if case .identifier(let text) = token.tokenKind { names.insert(text) }
            return .visitChildren
        }
    }

    private final class Renamer: SyntaxRewriter {
        let name: Swift::String
        init(name: Swift::String) {
            self.name = name
            super.init(viewMode: .sourceAccurate)
        }
        override func visit(_ node: ClosureExprSyntax) -> ExprSyntax { ExprSyntax(node) }
        override func visit(_ node: DeclReferenceExprSyntax) -> ExprSyntax {
            guard node.baseName.text == "$0" else { return ExprSyntax(node) }
            return ExprSyntax(node.with(\.baseName, node.baseName.with(\.tokenKind, .identifier(name))))
        }
    }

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
