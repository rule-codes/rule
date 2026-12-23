#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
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
            guard let root = Lint.Rule.Scope.File.root(of: source), let target = Lint.Scope.Target.name(of: source.path) else {
                return module
            }
            module.merge(Self.cached(directory: root + "/Sources/" + target))
            return module
        }

        static func collect(_ tree: SourceFileSyntax) -> Self {
            helpers(in: tree)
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
            for path in Lint.Rule.Scope.File.sources(under: folder) where !path.contains("Migration") {
                guard let text = Lint.Rule.Scope.File.text(at: path) else { continue }
                module.merge(Self.collect(Parser.parse(source: text)))
            }
            cache.withLock { $0[raw] = module }
            return module
        }
    }

    extension Lint.SQL.Module {

        private static func helpers(in tree: SourceFileSyntax) -> Self {
            var module = Lint.SQL.Module()
            for node in Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree) {
                guard let body = node.body else { continue }
                let queries = Lint.Syntax.collect(
                    FunctionCallExprSyntax.self,
                    in: body,
                    skipping: { $0.is(FunctionDeclSyntax.self) },
                    where: Lint.SQL.Read.isQuery
                )
                let executes = queries.filter {
                    $0.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "execute"
                }
                let parameters = node.signature.parameterClause.parameters
                let helper = Helper(
                    labels: parameters.map { $0.firstName.text },
                    defaulted: parameters.map { $0.defaultValue != nil },
                    queries: !queries.isEmpty,
                    executesOnly: !queries.isEmpty && queries.count == executes.count,
                    returnsRows: returnsRows(body)
                )
                module.helpers[node.name.text, default: []].append(helper)
            }
            return module
        }

        private static func returnsRows(_ body: CodeBlockSyntax) -> Swift::Bool {
            let fetches = Lint.Syntax.collect(
                FunctionCallExprSyntax.self,
                in: body,
                skipping: { $0.is(FunctionDeclSyntax.self) || $0.is(ClosureExprSyntax.self) },
                where: Lint.SQL.Read.isFetchAll
            )
            for fetch in fetches {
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
#endif
