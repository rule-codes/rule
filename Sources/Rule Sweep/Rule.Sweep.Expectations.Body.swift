#if Command
    import Rule
    import SwiftSyntax

    extension Rule.Sweep.Expectations {
        final class Body: SyntaxVisitor {
            let converter: SourceLocationConverter
            var words = Words(isShort: true)
            var checks: [Check] = []
            var known: Swift.Int?
            var locals: Swift.Set<Swift.String> = []

            init(converter: SourceLocationConverter) {
                self.converter = converter
                super.init(viewMode: .sourceAccurate)
            }

            override func visitPost(_ node: IdentifierPatternSyntax) { locals.insert(Words.plain(node.identifier.text)) }
            override func visitPost(_ node: StructDeclSyntax) { locals.insert(Words.plain(node.name.text)) }
            override func visitPost(_ node: FunctionDeclSyntax) { locals.insert(Words.plain(node.name.text)) }
            override func visitPost(_ node: FunctionParameterSyntax) { locals.insert(Words.plain((node.secondName ?? node.firstName).text)) }
            override func visitPost(_ node: ClosureParameterSyntax) { locals.insert(Words.plain((node.secondName ?? node.firstName).text)) }
            override func visitPost(_ node: ClosureShorthandParameterSyntax) { locals.insert(Words.plain(node.name.text)) }

            override func visitPost(_ node: VariableDeclSyntax) {
                for binding in node.bindings {
                    guard let name = binding.pattern.as(IdentifierPatternSyntax.self) else { continue }
                    let key = Words.plain(name.identifier.text)
                    words.values[key] = nil
                    guard node.bindingSpecifier.tokenKind == .keyword(.let), let value = binding.initializer?.value else { continue }
                    let written = words(value)
                    if written.count <= Words.longest { words.values[key] = written }
                }
            }

            override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
                guard ["expect", "require"].contains(node.macroName.text) else { return .visitChildren }
                let line = converter.location(for: node.positionAfterSkippingLeadingTrivia).line
                let written = Words(isShort: true)
                guard let first = node.arguments.first else {
                    checks.append(
                        Check(
                            line: line,
                            relation: node.additionalTrailingClosures.isEmpty ? .anything : .error,
                            subject: node.trailingClosure.map { words($0.statements) } ?? [],
                            expected: node.additionalTrailingClosures.flatMap { words($0.closure) },
                            tolerance: nil,
                            written: written(node)
                        )
                    )
                    return .visitChildren
                }
                if first.label?.text == "throws" {
                    let closure = node.trailingClosure.map { words($0.statements) } ?? node.arguments.dropFirst().flatMap { words($0.expression) }
                    let error = words(first.expression)
                    let isType = error.suffix(2) == [.mark("."), .name("self")]
                    let isAny = error.contains(.mark("any")) || error.first == .name("Never")
                    checks.append(
                        Check(
                            line: line,
                            relation: isAny ? .anything : isType ? .failure : .error,
                            subject: closure,
                            expected: error,
                            tolerance: nil,
                            written: written(node)
                        )
                    )
                } else if node.macroName.text == "expect" || !Self.isUsed(node) || first.expression.is(SequenceExprSyntax.self) {
                    append(first.expression, line: line, isRequired: node.macroName.text == "require")
                }
                return .visitChildren
            }

            override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
                let called = node.calledExpression
                let name = called.as(DeclReferenceExprSyntax.self)?.baseName.text ?? called.as(MemberAccessExprSyntax.self)?.declName.baseName.text ?? ""
                let line = converter.location(for: node.positionAfterSkippingLeadingTrivia).line
                if name == "withKnownIssue" { known = known ?? line }
                if name.hasPrefix("expect") || name.hasPrefix("assert") || name.contains("Snapshot") || name == "snapshot" || name == "confirmation" {
                    let closures = (node.trailingClosure.map { [$0] } ?? []) + node.additionalTrailingClosures.map(\.closure)
                    checks.append(
                        Check(
                            line: line,
                            relation: .other,
                            subject: [.name(name)] + words(node.arguments),
                            expected: name == "confirmation" ? [] : closures.flatMap { words($0.statements) },
                            tolerance: Self.tolerance(in: ExprSyntax(node)),
                            written: Words(isShort: true)(node)
                        )
                    )
                }
                return .visitChildren
            }

            private func append(_ expression: ExprSyntax, line: Swift.Int, isRequired: Swift.Bool) {
                let expression = Self.bare(expression)
                let elements = expression.as(SequenceExprSyntax.self).map { Swift.Array($0.elements) } ?? [expression]
                let operators = elements.map { $0.as(BinaryOperatorExprSyntax.self)?.operator.text }
                func add(_ relation: Relation, _ subject: [Word], _ expected: [Word] = []) {
                    checks.append(
                        Check(
                            line: line,
                            relation: relation,
                            subject: subject,
                            expected: expected,
                            tolerance: Self.tolerance(in: expression),
                            written: Words(isShort: true)(expression)
                        )
                    )
                }
                if operators.contains("||") || elements.contains(where: { $0.is(UnresolvedTernaryExprSyntax.self) }) {
                    add(.bound, words(expression))
                } else if operators.contains("&&") {
                    for part in elements.indices.split(whereSeparator: { operators[$0] == "&&" }) {
                        let list = ExprListSyntax(part.map { elements[$0] })
                        append(part.count == 1 ? elements[part.lowerBound] : ExprSyntax(SequenceExprSyntax(elements: list)), line: line, isRequired: false)
                    }
                } else if let index = operators.firstIndex(where: { ["==", "!=", "===", "!==", "<", "<=", ">", ">=", "~="].contains($0) }) {
                    var subject = elements[..<index].flatMap { words($0) }
                    var expected = elements[(index + 1)...].flatMap { words($0) }
                    if subject.compactMap(\.name).isEmpty, !expected.compactMap(\.name).isEmpty { swap(&subject, &expected) }
                    switch (operators[index], expected) {
                    case ("==", [.literal("true")]): add(.truth, subject)
                    case ("==", [.literal("false")]): add(.truth, [.name("!")] + subject)
                    case ("==", _) where Self.isSame(elements[..<index], elements[(index + 1)...]): break
                    case ("==", _), ("===", _): add(.equal, subject, expected)
                    case ("!=", [.literal("nil")]): add(.present, subject)
                    default: add(.bound, subject, [.name(operators[index] ?? "")] + expected)
                    }
                } else {
                    let written = words(expression)
                    let negated = expression.is(PrefixOperatorExprSyntax.self)
                    let call = expression.as(FunctionCallExprSyntax.self)?.calledExpression ?? expression.as(PrefixOperatorExprSyntax.self)?.expression ?? expression
                    let member = (call.as(FunctionCallExprSyntax.self)?.calledExpression ?? call).as(MemberAccessExprSyntax.self)?.declName.baseName.text ?? ""
                    if Self.tolerance(in: expression) != nil || member == "isApproximatelyEqual" {
                        add(.near, written)
                    } else if ["contains", "hasPrefix", "hasSuffix", "starts"].contains(member) || (negated && member == "isEmpty") {
                        add(.part, written)
                    } else {
                        add(isRequired && !negated ? .present : .truth, written)
                    }
                }
            }

            static func isUsed(_ node: MacroExpansionExprSyntax) -> Swift.Bool {
                var parent = node.parent
                while let next = parent, next.is(TryExprSyntax.self) || next.is(AwaitExprSyntax.self) || next.is(UnsafeExprSyntax.self) { parent = next.parent }
                return parent.map { !$0.is(CodeBlockItemSyntax.self) && !$0.is(ExprListSyntax.self) } ?? false
            }

            static func isSame(_ first: Swift.ArraySlice<ExprSyntax>, _ second: Swift.ArraySlice<ExprSyntax>) -> Swift.Bool {
                first.flatMap { Words()($0) } == second.flatMap { Words()($0) }
            }

            static func bare(_ expression: ExprSyntax) -> ExprSyntax {
                if let node = expression.as(TryExprSyntax.self) { return bare(node.expression) }
                if let node = expression.as(AwaitExprSyntax.self) { return bare(node.expression) }
                if let node = expression.as(UnsafeExprSyntax.self) { return bare(node.expression) }
                if let node = expression.as(TupleExprSyntax.self), node.elements.count == 1, let only = node.elements.first { return bare(only.expression) }
                return expression
            }

            static func tolerance(in expression: ExprSyntax) -> Swift.Double? {
                guard let call = expression.as(FunctionCallExprSyntax.self) else { return nil }
                let labels = ["absoluteTolerance", "relativeTolerance", "tolerance", "accuracy"]
                return call.arguments.first { labels.contains($0.label?.text ?? "") }
                    .flatMap { Swift.Double($0.expression.trimmedDescription.filter { $0 != "_" }) }
            }
        }
    }
#endif
