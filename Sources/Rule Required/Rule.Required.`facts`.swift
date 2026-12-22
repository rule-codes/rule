package import Rule
import SwiftParser
import SwiftSyntax

extension Rule.Required {
    package static func facts(in text: Swift.String) -> [Rule.Required.Fact] {
        let tree = Parser.parse(source: text)
        let reader = Reader(tree: tree)
        reader.walk(tree)
        return reader.facts
    }

    package static func spans(in text: Swift.String) -> [Rule.Required.Span] {
        let tree = Parser.parse(source: text)
        let reader = Reader(tree: tree)
        reader.walk(tree)
        return reader.spans
    }

    static func base(_ name: Swift.String) -> Swift.String {
        let plain = name.filter { $0 != "`" }
        guard let first = plain.first, first.isLetter || first == "_", let open = plain.firstIndex(of: "(") else {
            return plain.firstRange(of: "(_:").map { Swift.String(plain[..<$0.lowerBound]) } ?? plain
        }
        return Swift.String(plain[..<open])
    }
}

final class Reader: SyntaxVisitor {
    let converter: SourceLocationConverter
    var facts: [Rule.Required.Fact] = []
    var spans: [Rule.Required.Span] = []
    var types: [Swift.Bool] = []

    init(tree: SourceFileSyntax) {
        converter = SourceLocationConverter(fileName: "", tree: tree)
        super.init(viewMode: .sourceAccurate)
    }

    func line(_ position: AbsolutePosition) -> Swift.Int { converter.location(for: position).line }

    func record(_ node: some SyntaxProtocol, name: TokenSyntax, called: Swift.String? = nil, attributes: AttributeListSyntax, body: CodeBlockSyntax? = nil) {
        let isTest = attributes.contains { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription.split(separator: ".").last == "Test" }
        let signs = Signs(viewMode: .sourceAccurate)
        signs.walk(node)
        let first = line(node.positionAfterSkippingLeadingTrivia)
        spans.append(
            .init(
                name: called ?? name.text.filter { $0 != "`" },
                line: line(name.positionAfterSkippingLeadingTrivia),
                lines: first...Swift.max(first, line(node.endPositionBeforeTrailingTrivia)),
                role: isTest ? .test : signs.tests ? .suite : .helper,
                expects: signs.expects,
                refuses: signs.refuses,
                compares: signs.compares,
                body: isTest ? body.flatMap(Rule.Required.Body.init) : nil
            )
        )
    }

    func add(_ name: TokenSyntax, called: Swift.String? = nil, _ body: Rule.Required.Fact.Body, settable: Swift.Bool = false, failable: Swift.Bool = false) {
        facts.append(
            .init(
                name: called ?? name.text.filter { $0 != "`" },
                line: line(name.positionAfterSkippingLeadingTrivia),
                body: body,
                isSettable: settable,
                isFailable: failable
            )
        )
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node, name: node.name, attributes: node.attributes)
        return .visitChildren
    }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node, name: node.name, attributes: node.attributes)
        return .visitChildren
    }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node, name: node.name, attributes: node.attributes)
        return .visitChildren
    }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node, name: node.name, attributes: node.attributes)
        return .visitChildren
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node, name: node.name, attributes: node.attributes, body: node.body)
        add(node.name, node.body.map { $0.statements.isEmpty ? .stored : .written } ?? .absent)
        return .skipChildren
    }

    override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node, name: node.initKeyword, attributes: node.attributes)
        let names = Swift.Set(node.signature.parameterClause.parameters.map { ($0.secondName ?? $0.firstName).text })
        let body: Rule.Required.Fact.Body =
            node.body.map { $0.statements.allSatisfy { Self.assigns($0, from: names) } ? .assigning : .written } ?? .absent
        add(node.initKeyword, body, failable: node.optionalMark != nil)
        return .skipChildren
    }

    override func visit(_ node: DeinitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        add(node.deinitKeyword, node.body.map { $0.statements.isEmpty ? .stored : .written } ?? .absent)
        return .skipChildren
    }

    override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
        record(node, name: node.subscriptKeyword, attributes: node.attributes)
        let accessors = Self.accessors(node.accessorBlock)
        add(node.subscriptKeyword, accessors.written ? .written : .absent, settable: accessors.settable)
        return .skipChildren
    }

    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        let isStatic = node.modifiers.contains { $0.name.text == "static" || $0.name.text == "class" }
        for binding in node.bindings {
            guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self) else { continue }
            record(node, name: pattern.identifier, attributes: node.attributes)
            let accessors = Self.accessors(binding.accessorBlock)
            let body: Rule.Required.Fact.Body
            if binding.accessorBlock != nil {
                body = accessors.written ? .written : .absent
            } else if isStatic || node.parent?.parent?.is(CodeBlockItemListSyntax.self) == true {
                body = binding.initializer.map { Self.isBare($0.value) ? .stored : Self.isConstant($0.value) ? .constant : .written } ?? .stored
            } else {
                body = .stored
            }
            add(pattern.identifier, body, settable: accessors.settable)
        }
        return .skipChildren
    }

    static func accessors(_ block: AccessorBlockSyntax?) -> (written: Swift.Bool, settable: Swift.Bool) {
        guard let block else { return (false, false) }
        guard case .accessors(let accessors) = block.accessors else { return (true, false) }
        let written = accessors.filter { $0.body != nil }
        let setting = ["set", "_modify", "modify", "mutate", "yielding mutate"]
        return (!written.isEmpty, written.contains { setting.contains($0.accessorSpecifier.text) })
    }

    static func bare(_ expression: ExprSyntax) -> ExprSyntax {
        if let node = expression.as(UnsafeExprSyntax.self) { return bare(node.expression) }
        if let node = expression.as(ConsumeExprSyntax.self) { return bare(node.expression) }
        if let node = expression.as(CopyExprSyntax.self) { return bare(node.expression) }
        return expression
    }

    static func assigns(_ item: CodeBlockItemSyntax, from names: Swift.Set<Swift.String>) -> Swift.Bool {
        guard case .expr(let expression) = item.item, let sequence = bare(expression).as(SequenceExprSyntax.self),
            sequence.elements.count == 3
        else { return false }
        let elements = Swift.Array(sequence.elements)
        guard elements[1].is(AssignmentExprSyntax.self),
            let target = bare(elements[0]).as(MemberAccessExprSyntax.self), target.base?.trimmedDescription == "self",
            let value = bare(elements[2]).as(DeclReferenceExprSyntax.self)
        else { return false }
        let name = value.baseName.text
        return names.contains(name) && target.declName.baseName.text.filter { $0 != "`" } == name.filter { $0 != "`" }
    }

    static func isBare(_ expression: ExprSyntax) -> Swift.Bool {
        guard let call = expression.as(FunctionCallExprSyntax.self) else { return false }
        return call.arguments.isEmpty && call.trailingClosure == nil && isConstant(expression)
    }

    static func isConstant(_ expression: ExprSyntax) -> Swift.Bool {
        switch expression.as(ExprSyntaxEnum.self) {
        case .integerLiteralExpr, .floatLiteralExpr, .booleanLiteralExpr, .nilLiteralExpr, .stringLiteralExpr, .simpleStringLiteralExpr:
            return !expression.tokens(viewMode: .sourceAccurate).contains { $0.tokenKind == .leftParen }

        case .prefixOperatorExpr(let node): return isConstant(node.expression)
        case .arrayExpr(let node): return node.elements.allSatisfy { isConstant($0.expression) }

        case .dictionaryExpr(let node):
            guard case .elements(let elements) = node.content else { return true }
            return elements.allSatisfy { isConstant($0.key) && isConstant($0.value) }

        case .tupleExpr(let node): return node.elements.allSatisfy { isConstant($0.expression) }
        case .memberAccessExpr(let node): return node.base.map { isType($0) } ?? true

        case .functionCallExpr(let node):
            guard node.trailingClosure == nil, node.arguments.allSatisfy({ isConstant($0.expression) }) else { return false }
            return isType(node.calledExpression) || node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "init"

        case .sequenceExpr(let node):
            let elements = Swift.Array(node.elements)
            return elements.count == 3 && elements[1].is(UnresolvedAsExprSyntax.self) && isConstant(elements[0])

        default: return false
        }
    }

    static func isType(_ expression: ExprSyntax) -> Swift.Bool {
        if let node = expression.as(GenericSpecializationExprSyntax.self) { return isType(node.expression) }
        let name = expression.as(MemberAccessExprSyntax.self)?.declName.baseName ?? expression.as(DeclReferenceExprSyntax.self)?.baseName
        guard let first = name?.text.first(where: { $0 != "`" }) else { return false }
        return first.isUppercase || first.isNumber
    }
}
