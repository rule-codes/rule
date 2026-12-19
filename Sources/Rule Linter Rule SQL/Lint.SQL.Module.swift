internal import File_System
internal import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
internal import SwiftSyntax
internal import Synchronization

extension Lint.SQL {
    struct Module: Sendable {
        var helpers: [Swift::String: [Helper]] = [:]
    }
}

extension Lint.SQL.Module {

    static func of(_ source: borrowing Lint.Source.Parsed) -> Self {
        var module = Self.collect(source.tree)
        guard let root = Lint.Scope.File.root(of: source), let target = Lint.Scope.Target.name(of: source.path) else {
            return module
        }
        module.merge(Self.cached(directory: root + "/Sources/" + target))
        return module
    }

    static func collect(_ tree: SourceFileSyntax) -> Self {
        let collector = Collector()
        collector.walk(tree)
        return collector.module
    }

    mutating func merge(_ other: Self) {
        for (name, list) in other.helpers { helpers[name, default: []].append(contentsOf: list) }
    }

    func helper(_ call: FunctionCallExprSyntax) -> Helper? {
        let name: Swift::String
        if let reference = call.calledExpression.as(DeclReferenceExprSyntax.self) {
            name = reference.baseName.text
        } else if let member = call.calledExpression.as(MemberAccessExprSyntax.self) {
            name = member.declName.baseName.text
        } else {
            return nil
        }
        let labels = call.arguments.map { $0.label?.text ?? "_" }
        let candidates = (helpers[name] ?? []).filter { $0.accepts(labels) }
        guard let first = candidates.first, !Lint.SQL.Read.isQuery(call) else { return nil }
        guard candidates.allSatisfy({ $0.queries == first.queries && $0.returnsRows == first.returnsRows }) else {
            return nil
        }
        return first
    }

    // SAFETY: guards a per-folder cache shared by synchronous lint rule checks running in parallel.
    static let cache = Mutex<[Swift::String: Self]>([:])

    static func cached(directory raw: Swift::String) -> Self {
        if let hit = cache.withLock({ $0[raw] }) { return hit }
        var module = Self()
        let folder: File.Directory
        do throws(File.Path.Error) {
            folder = try File.Directory(validating: raw)
        } catch {
            return module
        }
        for path in Lint.Scope.File.sources(under: folder) where !path.contains("Migration") {
            guard let text = Lint.Scope.File.text(at: path) else { continue }
            module.merge(Self.collect(Parser.parse(source: text)))
        }
        cache.withLock { $0[raw] = module }
        return module
    }
}

extension Lint.SQL.Module {

    private final class Collector: SyntaxVisitor {
        var module = Lint.SQL.Module()

        init() {
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            guard let body = node.body else { return .visitChildren }
            let finder = Finder()
            finder.walk(body)
            let parameters = node.signature.parameterClause.parameters
            let helper = Helper(
                labels: parameters.map { $0.firstName.text },
                defaulted: parameters.map { $0.defaultValue != nil },
                queries: finder.queries > 0,
                executesOnly: finder.queries > 0 && finder.queries == finder.executes,
                returnsRows: Self.returnsRows(body)
            )
            module.helpers[node.name.text, default: []].append(helper)
            return .visitChildren
        }

        static func returnsRows(_ body: CodeBlockSyntax) -> Swift::Bool {
            let finder = FetchFinder()
            finder.walk(body)
            for fetch in finder.fetches {
                let (top, reducer) = Lint.SQL.Read.carried(ExprSyntax(fetch))
                guard reducer == nil else { continue }
                if top.parent?.is(ReturnStmtSyntax.self) == true { return true }
                if let item = top.parent?.as(CodeBlockItemSyntax.self), let list = item.parent?.as(CodeBlockItemListSyntax.self),
                    list.last?.id == item.id, list.parent?.id == body.id
                {
                    return true
                }
            }
            return false
        }
    }

    private final class Finder: SyntaxVisitor {
        var queries = 0
        var executes = 0

        init() {
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            if Lint.SQL.Read.isQuery(node) {
                queries += 1
                if node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "execute" {
                    executes += 1
                }
            }
            return .visitChildren
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    }

    private final class FetchFinder: SyntaxVisitor {
        var fetches: [FunctionCallExprSyntax] = []

        init() {
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            if Lint.SQL.Read.isFetchAll(node) { fetches.append(node) }
            return .visitChildren
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
        override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
    }
}
