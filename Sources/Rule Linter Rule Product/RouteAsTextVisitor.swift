public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `route as text` = Lint.Rule(
        id: "route as text",
        default: .warning,
        controls: [
            .init(
                id: "route as text switch over a bound path",
                source: "import HTTP\nlet root = \"/\"\n"
                    + "func handle(_ request: HTTP.Request) async -> HTTP.Response {\n"
                    + "    let path = Swift.String((request.target.reference ?? \"\").prefix { $0 != \"?\" })\n"
                    + "    if path.hasPrefix(\"/v2/\") { return await served.publishing(request) }\n"
                    + "    switch path {\n    case root: return home()\n    default: return missing()\n    }\n}",
                path: "Sources/Delivery Server/Server.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "route as text method and path",
                source: "import IETF_RFC_9110\n"
                    + "func handle(_ request: HTTP.Request) async -> HTTP.Response {\n"
                    + "    let path = request.target.path\n"
                    + "    let parts = path.split(separator: \"/\")\n"
                    + "    switch (request.method, path) {\n    case (.post, \"/account/name\"): return rename()\n"
                    + "    default: return missing()\n    }\n}",
                path: "Sources/Identity Server/Account.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "route as text through a router",
                source: "import HTTP\n"
                    + "func handle(_ request: HTTP.Request) async -> HTTP.Response {\n"
                    + "    guard let route = try? Route.router.parse(request) else { return missing() }\n"
                    + "    switch route {\n    case .home: return home()\n    case .account(let id): return account(id)\n    }\n}",
                path: "Sources/Census Server/Server.swift",
                expectation: .clean
            ),
            .init(
                id: "route as text file paths",
                source: "import HTTP\n"
                    + "func load(_ path: Swift.String) -> Bool {\n"
                    + "    let parts = path.split(separator: \"/\")\n"
                    + "    return path.hasPrefix(\"/usr\") || parts.last == \"Package.swift\"\n}",
                path: "Sources/Census Server/Files.swift",
                expectation: .clean
            ),
            .init(
                id: "route as text without http",
                source: "func handle(_ request: Request) {\n"
                    + "    if request.target.path == \"/\" { home() }\n}",
                path: "Sources/Census Server/Server.swift",
                expectation: .clean
            ),
            .init(
                id: "route as text in tests",
                source: "import HTTP\nlet home = request.target.path == \"/\"",
                path: "Tests/Census Server Tests/Server Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "route as text") { place in
                guard !place.test else { return nil }
                let imports = source.tree.statements.compactMap { $0.item.as(ImportDeclSyntax.self) }
                    .compactMap { $0.path.first?.name.text }
                guard imports.contains(where: { $0 == "HTTP" || $0 == "IETF_RFC_9110" }) else { return [] }
                return RouteAsTextVisitor.findings(in: source.tree).map { found in
                    (
                        found.position,
                        "[route as text]: a request is read into a route by an http-router router, the value "
                            + "that also prints the route's address. `\(place.target)` routes by its path as "
                            + "text (\(found.text)); give it a route type with a router."
                    )
                }
            }
        }
    )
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
        if let decl = node.as(FunctionDeclSyntax.self) {
            enter(node, decl.signature.parameterClause.parameters)
        } else if let decl = node.as(InitializerDeclSyntax.self) {
            enter(node, decl.signature.parameterClause.parameters)
        } else if let decl = node.as(SubscriptDeclSyntax.self) {
            enter(node, decl.parameterClause.parameters)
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
