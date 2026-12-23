#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `route as text` = Lint.Rule(.`route as text`) { source in
            Lint.Rule.productSites(source) { place in
                guard !place.test else { return nil }
                let imports = source.tree.statements.compactMap { $0.item.as(ImportDeclSyntax.self) }
                    .compactMap { $0.path.first?.name.text }
                guard imports.contains(where: { $0 == "HTTP" || $0 == "IETF_RFC_9110" }) else { return [] }
                return RouteAsTextVisitor.findings(in: source.tree).map { found in
                    Lint.Rule.Site(
                        at: found.position,
                        here: "`\(place.target)` routes by its path as text (\(found.text)); give it a route type with a router."
                    )
                }
            }
        }
    }

    private struct RouteAsTextVisitor {
        var found: [(position: AbsolutePosition, text: Swift::String)] = []
        var bound: Swift::Set<Swift::String> = []
        var scopes: [(node: Syntax, bound: Swift::Set<Swift::String>)] = []
        var constants: Swift::Set<Swift::String> = []
    }

    extension RouteAsTextVisitor {

        static let comparisons: Swift::Set<Swift::String> = ["hasPrefix", "hasSuffix", "contains"]

        static let relative: Swift::Set<Swift::String> = ["/", "//"]

        static func findings(in tree: some SyntaxProtocol) -> [(position: AbsolutePosition, text: Swift::String)] {
            var visitor = RouteAsTextVisitor()
            Lint.Syntax.walk(in: tree) { node in
                visitor.leave(toward: node)
                visitor.visit(node)
                return .visitChildren
            }
            return visitor.found
        }

        private mutating func leave(toward node: Syntax) {
            while let scope = scopes.last, !Self.contains(scope.node, node) {
                bound = scope.bound
                scopes.removeLast()
            }
        }

        private static func contains(_ ancestor: Syntax, _ node: Syntax) -> Swift::Bool {
            var current: Syntax? = node
            while let candidate = current {
                if candidate.id == ancestor.id { return true }
                current = candidate.parent
            }
            return false
        }

        private mutating func enter(_ node: Syntax, _ parameters: FunctionParameterListSyntax?) {
            scopes.append((node, bound))
            for parameter in parameters ?? [] { bound.remove((parameter.secondName ?? parameter.firstName).text) }
        }

        private mutating func visit(_ node: Syntax) {
            if let parameters = Lint.Scope.Declaration.parameters(of: node) {
                enter(node, parameters)
            } else if node.is(AccessorDeclSyntax.self) {
                enter(node, nil)
            } else if let binding = node.as(PatternBindingSyntax.self) {
                visit(binding)
            } else if let condition = node.as(OptionalBindingConditionSyntax.self) {
                if let name = condition.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                    let value = condition.initializer?.value, read(value)
                {
                    bound.insert(name)
                }
            } else if let sequence = node.as(SequenceExprSyntax.self) {
                visit(sequence)
            } else if let call = node.as(FunctionCallExprSyntax.self) {
                visit(call)
            } else if let switchExpr = node.as(SwitchExprSyntax.self) {
                visit(switchExpr)
            }
        }

        private mutating func visit(_ node: PatternBindingSyntax) {
            guard let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                let value = node.initializer?.value
            else { return }
            if value.is(StringLiteralExprSyntax.self) { constants.insert(name) }
            if read(value) { bound.insert(name) }
        }

        private mutating func visit(_ node: SequenceExprSyntax) {
            let elements = Swift::Array(node.elements)
            for index in elements.indices.dropFirst().dropLast() {
                guard let text = elements[index].as(BinaryOperatorExprSyntax.self)?.operator.text,
                    text == "==" || text == "!="
                else { continue }
                let left = elements[index - 1]
                let right = elements[index + 1]
                if (read(left) && right.is(StringLiteralExprSyntax.self))
                    || (read(right) && left.is(StringLiteralExprSyntax.self))
                {
                    found.append((left.positionAfterSkippingLeadingTrivia, "`\(text)` with a literal"))
                }
            }
        }

        private mutating func visit(_ node: FunctionCallExprSyntax) {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self), let base = member.base,
                read(base)
            else { return }
            let name = member.declName.baseName.text
            let literal = node.arguments.first?.expression.as(StringLiteralExprSyntax.self)
            if Self.comparisons.contains(name), let literal, node.arguments.count == 1,
                !(name == "hasPrefix" && Self.relative.contains(ProductMarkupVisitor.plain(literal)))
            {
                found.append((node.positionAfterSkippingLeadingTrivia, "`\(name)` with a literal"))
            } else if name == "split", node.arguments.first?.label?.text == "separator",
                literal.map(ProductMarkupVisitor.plain) == "/"
            {
                found.append((node.positionAfterSkippingLeadingTrivia, "`split(separator: \"/\")`"))
            }
        }

        private mutating func visit(_ node: SwitchExprSyntax) {
            let subject = node.subject
            let subjects = subject.as(TupleExprSyntax.self).map { Swift::Array($0.elements.map(\.expression)) } ?? [subject]
            guard subjects.contains(where: { read($0) }) else { return }
            let constants = constants
            let literal = node.cases.contains { element in
                guard let label = element.as(SwitchCaseSyntax.self)?.label.as(SwitchCaseLabelSyntax.self) else {
                    return false
                }
                return label.caseItems.contains { item in
                    item.pattern.tokens(viewMode: .sourceAccurate).contains { token in
                        if case .stringSegment = token.tokenKind { return true }
                        if case .identifier(let name) = token.tokenKind { return constants.contains(name) }
                        return false
                    }
                }
            }
            if literal { found.append((node.switchKeyword.positionAfterSkippingLeadingTrivia, "a `switch` over it")) }
        }

        private func read(_ expression: ExprSyntax) -> Swift::Bool {
            for token in expression.tokens(viewMode: .sourceAccurate) {
                if case .identifier(let name) = token.tokenKind {
                    if bound.contains(name), token.parent?.is(DeclReferenceExprSyntax.self) == true,
                        token.parent?.parent?.as(MemberAccessExprSyntax.self)?.declName.baseName.id != token.id
                    {
                        return true
                    }
                    guard name == "reference" || name == "path",
                        let access = token.parent?.parent?.as(MemberAccessExprSyntax.self),
                        access.declName.baseName.id == token.id,
                        access.base?.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "target"
                    else { continue }
                    return true
                }
            }
            return false
        }
    }
#endif
