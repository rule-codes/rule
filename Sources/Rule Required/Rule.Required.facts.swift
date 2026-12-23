#if Command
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

        func add(
            _ name: TokenSyntax,
            called: Swift.String? = nil,
            _ body: Rule.Required.Fact.Body,
            settable: Swift.Bool = false,
            failable: Swift.Bool = false,
            construction: Rule.Required.Construction? = nil,
            delegation: Rule.Required.Delegation? = nil
        ) {
            facts.append(
                .init(
                    name: called ?? name.text.filter { $0 != "`" },
                    line: line(name.positionAfterSkippingLeadingTrivia),
                    body: body,
                    isSettable: settable,
                    isFailable: failable,
                    construction: construction,
                    delegation: delegation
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
            let construction = node.body.flatMap {
                Self.construction($0.statements, returning: node.signature.returnClause?.type, taking: node.signature.parameterClause.parameters)
            }
            let delegation = node.body.flatMap { Self.delegation($0.statements, taking: node.signature.parameterClause.parameters) }
            add(
                node.name,
                node.body.map { $0.statements.isEmpty ? .stored : .written } ?? .absent,
                construction: construction,
                delegation: delegation
            )
            return .skipChildren
        }

        override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
            record(node, name: node.initKeyword, attributes: node.attributes)
            let names = Swift.Set(node.signature.parameterClause.parameters.map { ($0.secondName ?? $0.firstName).text })
            let body: Rule.Required.Fact.Body =
                node.body.map { $0.statements.allSatisfy { Self.assigns($0, from: names) } ? .assigning : .written } ?? .absent
            let delegation = node.body.flatMap { Self.delegation($0.statements, taking: node.signature.parameterClause.parameters) }
            add(node.initKeyword, body, failable: node.optionalMark != nil, delegation: delegation)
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
                let getter = accessors.settable ? nil : Self.getter(binding.accessorBlock)
                let construction = getter.flatMap { Self.construction($0, returning: binding.typeAnnotation?.type, taking: []) }
                add(pattern.identifier, body, settable: accessors.settable, construction: construction)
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

        static func getter(_ block: AccessorBlockSyntax?) -> CodeBlockItemListSyntax? {
            switch block?.accessors {
            case .getter(let statements): return statements

            case .accessors(let accessors):
                guard accessors.count == 1, let only = accessors.first, only.accessorSpecifier.text == "get" else { return nil }
                return only.body?.statements

            case nil: return nil
            }
        }

        static func only(_ statements: CodeBlockItemListSyntax) -> ExprSyntax? {
            guard statements.count == 1, let item = statements.first?.item else { return nil }
            if case .expr(let expression) = item { return bare(expression) }
            guard case .stmt(let statement) = item, let expression = statement.as(ReturnStmtSyntax.self)?.expression else { return nil }
            return bare(expression)
        }

        static func construction(
            _ statements: CodeBlockItemListSyntax,
            returning type: TypeSyntax?,
            taking parameters: FunctionParameterListSyntax
        ) -> Rule.Required.Construction? {
            guard let type, let call = only(statements)?.as(FunctionCallExprSyntax.self), call.additionalTrailingClosures.isEmpty,
                !call.arguments.isEmpty || call.trailingClosure != nil, let built = built(call.calledExpression),
                parameters.allSatisfy({ isClosure($0.type) })
            else { return nil }
            let closures = Swift.Set(parameters.map { ($0.secondName ?? $0.firstName).text })
            var taken: Swift.Set<Swift.String> = []
            for argument in call.arguments {
                let value = bare(argument.expression)
                if let name = value.as(DeclReferenceExprSyntax.self)?.baseName.text, name.first?.isUppercase != true {
                    taken.insert(name)
                    continue
                }
                guard let member = value.as(MemberAccessExprSyntax.self), let base = member.base,
                    member.declName.baseName.text == "self" ? isType(base) : base.trimmedDescription == "self"
                else { return nil }
            }
            if let closure = call.trailingClosure {
                guard closure.signature == nil, let made = only(closure.statements)?.as(FunctionCallExprSyntax.self), made.arguments.isEmpty,
                    made.trailingClosure == nil
                else { return nil }
                if let name = made.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text, closures.contains(name) {
                    taken.insert(name)
                } else if !isType(made.calledExpression) {
                    return nil
                }
            }
            guard closures.isSubset(of: taken) else { return nil }
            if type.as(SomeOrAnyTypeSyntax.self) != nil { return .init(built: built, declared: nil) }
            return components(type).map { .init(built: built, declared: $0) }
        }

        static func delegation(
            _ statements: CodeBlockItemListSyntax,
            taking parameters: FunctionParameterListSyntax
        ) -> Rule.Required.Delegation? {
            guard statements.count == 1, let item = statements.first, !item.trimmedDescription.contains("\n"),
                var expression = assigned(item) ?? only(statements)
            else { return nil }
            while let inner = expression.as(TryExprSyntax.self)?.expression ?? expression.as(AwaitExprSyntax.self)?.expression {
                expression = bare(inner)
            }
            if let member = expression.as(MemberAccessExprSyntax.self), member.base.map(isType) ?? true { return .fixed }
            let names = Swift.Set(parameters.map { ($0.secondName ?? $0.firstName).text })
            var passed: Swift.Set<Swift.String> = []
            guard expression.is(FunctionCallExprSyntax.self), passes(expression, names: names, into: &passed), names.isSubset(of: passed)
            else { return nil }
            return .forwarding
        }

        static func assigned(_ item: CodeBlockItemSyntax) -> ExprSyntax? {
            guard case .expr(let expression) = item.item, let sequence = bare(expression).as(SequenceExprSyntax.self), sequence.elements.count == 3
            else { return nil }
            let elements = Swift.Array(sequence.elements)
            guard elements[0].trimmedDescription == "self", elements[1].is(AssignmentExprSyntax.self) else { return nil }
            return bare(elements[2])
        }

        static func passes(_ expression: ExprSyntax, names: Swift.Set<Swift.String>, into passed: inout Swift.Set<Swift.String>) -> Swift.Bool {
            let value = bare(expression)
            if let node = value.as(DeclReferenceExprSyntax.self) {
                passed.insert(node.baseName.text)
                return true
            }
            if let node = value.as(GenericSpecializationExprSyntax.self) { return passes(node.expression, names: names, into: &passed) }
            if let node = value.as(MemberAccessExprSyntax.self) {
                return node.base.map { passes($0, names: names, into: &passed) } ?? true
            }
            guard let call = value.as(FunctionCallExprSyntax.self), call.trailingClosure == nil,
                passes(call.calledExpression, names: names, into: &passed)
            else { return false }
            for argument in call.arguments {
                let taken = bare(argument.expression)
                let isPlain = taken.is(DeclReferenceExprSyntax.self) || taken.is(MemberAccessExprSyntax.self)
                guard isPlain, passes(taken, names: names, into: &passed) else { return false }
            }
            return true
        }

        static func isClosure(_ type: TypeSyntax) -> Swift.Bool {
            if let node = type.as(AttributedTypeSyntax.self) { return isClosure(node.baseType) }
            return type.is(FunctionTypeSyntax.self)
        }

        static func built(_ expression: ExprSyntax) -> [Swift.String]? {
            if let node = expression.as(GenericSpecializationExprSyntax.self) { return built(node.expression) }
            if let node = expression.as(DeclReferenceExprSyntax.self) { return isType(expression) ? [plain(node.baseName)] : nil }
            guard let member = expression.as(MemberAccessExprSyntax.self) else { return nil }
            if member.declName.baseName.text == "init" {
                guard let base = member.base else { return [] }
                return built(base)
            }
            guard isType(expression), let base = member.base else { return nil }
            return path(base).map { $0 + [plain(member.declName.baseName)] }
        }

        static func path(_ expression: ExprSyntax) -> [Swift.String]? {
            if let node = expression.as(GenericSpecializationExprSyntax.self) { return path(node.expression) }
            if let node = expression.as(DeclReferenceExprSyntax.self) { return [plain(node.baseName)] }
            guard let member = expression.as(MemberAccessExprSyntax.self), let base = member.base else { return nil }
            return path(base).map { $0 + [plain(member.declName.baseName)] }
        }

        static func components(_ type: TypeSyntax) -> [Swift.String]? {
            if let node = type.as(IdentifierTypeSyntax.self) { return [plain(node.name)] }
            guard let member = type.as(MemberTypeSyntax.self) else { return nil }
            return components(member.baseType).map { $0 + [plain(member.name)] }
        }

        static func plain(_ token: TokenSyntax) -> Swift.String { token.text.filter { $0 != "`" } }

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
#endif
