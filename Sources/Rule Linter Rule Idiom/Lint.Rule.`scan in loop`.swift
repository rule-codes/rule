public import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Rule {
    public static let `scan in loop` = Lint.Rule(
        id: "scan in loop",
        default: .warning,
        controls: [
            .init(
                id: "scan in loop over rows read before the loop",
                source: """
                    func depths(_ entries: [Entry], _ placements: [Placement]) -> [Int] {
                      var depths: [Int] = []
                      for placement in placements { depths.append(entries.first { $0.name == placement.name }?.depth ?? 0) }
                      return depths
                    }
                    """,
                path: "Sources/Idiom Consumer/Depths.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "scan in loop inside a filter",
                source: """
                    struct Pages { let hidden: [String]
                      func shown(_ entries: [Entry]) -> [Entry] { entries.filter { entry in !hidden.contains { $0 == entry.name } } }
                    }
                    """,
                path: "Sources/Idiom Consumer/Pages.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "scan in loop over the element's own collection",
                source: """
                    func tagged(_ entries: [Entry]) -> [Entry] {
                      var found: [Entry] = []
                      for entry in entries where entry.tags.contains(where: { $0 == "x" }) { found.append(entry) }
                      for entry in entries { let tags = entry.tags; if tags.contains(where: { $0.isEmpty }) { found.append(entry) } }
                      return found
                    }
                    """,
                path: "Sources/Idiom Consumer/Tagged.swift",
                expectation: .clean
            ),
            .init(
                id: "scan in loop over a small fixed collection",
                source: """
                    func kinds(_ names: [String]) -> [String] {
                      let known = ["linux", "macos"]
                      return names.filter { name in known.contains { $0 == name } || Kind.allCases.contains { $0.rawValue == name } || ["a", "b"].contains { $0 == name } }
                    }
                    """,
                path: "Sources/Idiom Consumer/Kinds.swift",
                expectation: .clean
            ),
            .init(
                id: "scan in loop over a list bound to a literal at file or type scope",
                source: """
                    let words = ["Core", "Shared"]
                    struct Stratum {
                      static let roles = ["App", "Server"]
                      static func kept(_ names: [String]) -> [String] {
                        names.filter { name in words.contains { name.hasSuffix($0) } && !roles.contains { name.hasPrefix($0) } }
                      }
                    }
                    """,
                path: "Sources/Idiom Consumer/Stratum.swift",
                expectation: .clean
            ),
            .init(
                id: "scan in loop over a list bound at file scope to a call",
                source: """
                    let known = load()
                    func kept(_ names: [String]) -> [String] { names.filter { name in known.contains { $0 == name } } }
                    """,
                path: "Sources/Idiom Consumer/Known.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "scan in loop over rows of a fetch is left to reduced fetch",
                source: """
                    func names(_ db: borrowing SQLite.Connection, _ places: [Placement]) throws -> [String] {
                      let rows = try Entry.fetch.all(db, maximum: 500)
                      return places.map { place in rows.first { $0.name == place.name }?.title ?? "" }
                    }
                    """,
                path: "Sources/Idiom Consumer/Names.swift",
                expectation: .clean
            ),
            .init(
                id: "scan in loop outside a loop",
                source: """
                    func open(_ entries: [Entry]) -> Entry? { entries.first { $0.isOpen } }
                    """,
                path: "Sources/Idiom Consumer/Open.swift",
                expectation: .clean
            ),
            .init(
                id: "scan in loop in a test file",
                source: """
                    for name in names { #expect(entries.contains { $0.name == name }) }
                    """,
                path: "Tests/Idiom Consumer Tests/Entries Tests.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            guard !Lint.Scope.Target.isTest(source.path) else {
                return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            }
            let visitor = IdiomScanInLoopVisitor()
            visitor.walk(source.tree)
            let findings = visitor.scans.map { scan in
                Lint.Scope.record(
                    at: scan,
                    in: source,
                    severity: severity,
                    identifier: "scan in loop",
                    message: idiomScanInLoopMessage
                )
            }
            return Lint.Rule.Observation(findings: findings, coverage: .measured)
        }
    )
}

internal let idiomScanInLoopMessage: Swift::String =
    "[scan in loop]: a linear search (`filter`, `first`, `last`, `contains`, `firstIndex` or `lastIndex` with a "
    + "closure) runs over a collection declared outside the loop or the closure around it, once per pass. The work "
    + "grows with both sizes. Fix: build a `Set` or a `Dictionary` of that collection once, before the loop, and look "
    + "each one up. A literal, a static list, the element's own collections and the rows of a `fetch.all` are not read: `reduced fetch` reports those, and its fix, one query, removes the scan."

internal final class IdiomScanInLoopVisitor: SyntaxVisitor {
    var scans: [Syntax] = []

    static let searching: Swift::Set<Swift::String> = ["filter", "first", "last", "contains", "firstIndex", "lastIndex"]

    static let iterating: Swift::Set<Swift::String> = [
        "map", "compactMap", "flatMap", "forEach", "filter", "first", "last", "contains", "firstIndex", "lastIndex",
        "allSatisfy", "reduce", "sorted", "sort", "min", "max", "partition", "removeAll",
    ]

    init() {
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            Self.searching.contains(member.declName.baseName.text),
            Self.searches(node),
            let receiver = member.base,
            let context = Self.loop(around: Syntax(node)),
            let root = Self.root(of: receiver),
            Self.outside(root, of: context, at: Syntax(node))
        else { return .visitChildren }
        scans.append(Syntax(member.declName.baseName))
        return .visitChildren
    }

    private static func searches(_ call: FunctionCallExprSyntax) -> Swift::Bool {
        call.trailingClosure != nil || call.arguments.contains { $0.expression.is(ClosureExprSyntax.self) }
    }

    private static func loop(around node: Syntax) -> Syntax? {
        var current = node
        while let parent = current.parent {
            if parent.is(FunctionDeclSyntax.self) || parent.is(InitializerDeclSyntax.self)
                || parent.is(AccessorDeclSyntax.self) || parent.is(DeinitializerDeclSyntax.self)
                || parent.is(SubscriptDeclSyntax.self)
            {
                return nil
            }
            if let body = parent.as(CodeBlockSyntax.self),
                body.parent?.as(ForStmtSyntax.self).map({ !fixed($0.sequence) }) == true
                    || body.parent?.is(WhileStmtSyntax.self) == true || body.parent?.is(RepeatStmtSyntax.self) == true
            {
                return body.parent
            }
            if let closure = parent.as(ClosureExprSyntax.self), iterates(closure) {
                return Syntax(closure)
            }
            current = parent
        }
        return nil
    }

    private static func iterates(_ closure: ClosureExprSyntax) -> Swift::Bool {
        let call: FunctionCallExprSyntax? =
            if let direct = closure.parent?.as(FunctionCallExprSyntax.self) {
                direct
            } else if let argument = closure.parent?.as(LabeledExprSyntax.self) {
                argument.parent?.parent?.as(FunctionCallExprSyntax.self)
            } else {
                nil
            }
        guard let call, let member = call.calledExpression.as(MemberAccessExprSyntax.self) else { return false }
        return iterating.contains(member.declName.baseName.text) && !(member.base.map(fixed) ?? false)
            && !defaulted(call)
    }

    private static func fixed(_ sequence: ExprSyntax) -> Swift::Bool {
        if sequence.is(ArrayExprSyntax.self) { return true }
        guard let member = sequence.as(MemberAccessExprSyntax.self) else { return false }
        if member.declName.baseName.text == "lazy", let base = member.base { return fixed(base) }
        return member.declName.baseName.text == "allCases"
    }

    private static func defaulted(_ call: FunctionCallExprSyntax) -> Swift::Bool {
        var current = Syntax(call)
        while let parent = current.parent, parent.is(TryExprSyntax.self) || parent.is(AwaitExprSyntax.self) {
            current = parent
        }
        guard let list = current.parent?.as(ExprListSyntax.self),
            let index = list.firstIndex(where: { Syntax($0) == current })
        else { return false }
        let next = list.index(after: index)
        guard next != list.endIndex else { return false }
        return list[next].as(BinaryOperatorExprSyntax.self)?.operator.text == "??"
    }

    private static func root(of receiver: ExprSyntax) -> Swift::String? {
        var current = receiver
        while true {
            if let member = current.as(MemberAccessExprSyntax.self) {
                guard let base = member.base else { return nil }
                if let reference = base.as(DeclReferenceExprSyntax.self), reference.baseName.text == "self" {
                    return member.declName.baseName.text
                }
                current = base
            } else if let call = current.as(FunctionCallExprSyntax.self), call.arguments.isEmpty,
                call.trailingClosure == nil
            {
                current = call.calledExpression
            } else if current.is(FunctionCallExprSyntax.self) || current.is(SubscriptCallExprSyntax.self) {
                return nil
            } else if let optional = current.as(OptionalChainingExprSyntax.self) {
                current = optional.expression
            } else if let forced = current.as(ForceUnwrapExprSyntax.self) {
                current = forced.expression
            } else if let tuple = current.as(TupleExprSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
                current = only.expression
            } else if let reference = current.as(DeclReferenceExprSyntax.self) {
                let name = reference.baseName.text
                guard let first = name.first, !first.isUppercase, first != "$" else { return nil }
                return name
            } else {
                return nil
            }
        }
    }

    private static func outside(_ name: Swift::String, of context: Syntax, at node: Syntax) -> Swift::Bool {
        let inside = IdiomDeclaredNames()
        inside.walk(context)
        if inside.names.contains(name) { return false }
        var enclosing = context.parent.flatMap { loop(around: $0) }
        while let each = enclosing {
            if elements(of: each).contains(name) { return false }
            enclosing = each.parent.flatMap { loop(around: $0) }
        }
        let fixed = IdiomFixedBindings()
        fixed.walk(context.root)
        if fixed.names.contains(name) { return false }
        guard let function = function(around: context) else { return true }
        let literals = IdiomLiteralBindings()
        literals.walk(function)
        return !literals.names.contains(name)
    }

    private static func elements(of loop: Syntax) -> Swift::Set<Swift::String> {
        let names = IdiomDeclaredNames()
        if let statement = loop.as(ForStmtSyntax.self) {
            names.walk(statement.pattern)
        } else if let closure = loop.as(ClosureExprSyntax.self), let signature = closure.signature {
            names.walk(signature)
        }
        var found = names.names
        if loop.is(ClosureExprSyntax.self) { found.insert("$0") }
        return found
    }

    private static func function(around node: Syntax) -> Syntax? {
        var current = node.parent
        while let candidate = current {
            if candidate.is(FunctionDeclSyntax.self) || candidate.is(InitializerDeclSyntax.self)
                || candidate.is(AccessorDeclSyntax.self)
            {
                return candidate
            }
            current = candidate.parent
        }
        return nil
    }
}

private final class IdiomDeclaredNames: SyntaxVisitor {
    var names: Swift::Set<Swift::String> = []

    init() {
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: IdentifierPatternSyntax) -> SyntaxVisitorContinueKind {
        names.insert(node.identifier.text)
        return .visitChildren
    }

    override func visit(_ node: ClosureShorthandParameterSyntax) -> SyntaxVisitorContinueKind {
        names.insert(node.name.text)
        return .visitChildren
    }

    override func visit(_ node: ClosureParameterSyntax) -> SyntaxVisitorContinueKind {
        names.insert((node.secondName ?? node.firstName).text)
        return .visitChildren
    }
}

private final class IdiomFixedBindings: SyntaxVisitor {
    var names: Swift::Set<Swift::String> = []

    init() {
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: CodeBlockSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visit(_ node: AccessorBlockSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        guard node.bindingSpecifier.tokenKind == .keyword(.let) else { return .skipChildren }
        for binding in node.bindings {
            if let pattern = binding.pattern.as(IdentifierPatternSyntax.self), let value = binding.initializer?.value,
                value.is(ArrayExprSyntax.self) || value.is(DictionaryExprSyntax.self)
            {
                names.insert(pattern.identifier.text)
            }
        }
        return .skipChildren
    }
}

private final class IdiomLiteralBindings: SyntaxVisitor {
    var names: Swift::Set<Swift::String> = []

    init() {
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: PatternBindingSyntax) -> SyntaxVisitorContinueKind {
        if let pattern = node.pattern.as(IdentifierPatternSyntax.self), let value = node.initializer?.value,
            value.is(ArrayExprSyntax.self) || value.is(DictionaryExprSyntax.self)
                || value.trimmedDescription.contains(".fetch.all(")
        {
            names.insert(pattern.identifier.text)
        }
        return .visitChildren
    }
}
