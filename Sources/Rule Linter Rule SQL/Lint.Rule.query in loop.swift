#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `query in loop` = Lint.Rule(.`query in loop`) { source in
            QueryInLoopVisitor(module: Lint.SQL.Module.of(source), in: source.tree).queries.map { Site($0) }
        }
    }

    internal struct QueryInLoopVisitor {
        var queries: [Syntax] = []
        private var seen: Swift::Set<AbsolutePosition> = []
        let module: Lint.SQL.Module

        init(module: Lint.SQL.Module = Lint.SQL.Module(), in tree: some SyntaxProtocol) {
            self.module = module
            for node in Lint.Syntax.collect(Syntax.self, in: tree) {
                if let loop = node.as(ForStmtSyntax.self) {
                    visit(loop)
                } else if let loop = node.as(WhileStmtSyntax.self) {
                    find(in: Syntax(loop.body))
                } else if let loop = node.as(RepeatStmtSyntax.self) {
                    find(in: Syntax(loop.body))
                } else if let call = node.as(FunctionCallExprSyntax.self) {
                    visit(call)
                }
            }
        }
    }

    private struct QueryFinder {
        let listed: Swift::Set<Swift::String>
        let module: Lint.SQL.Module

    }

    extension QueryInLoopVisitor {

        static let iterating: Swift::Set<Swift::String> = ["map", "compactMap", "flatMap", "forEach"]

        private mutating func visit(_ node: ForStmtSyntax) {
            guard !Self.batched(node.sequence), !Self.fixed(node.sequence) else { return }
            find(in: Syntax(node.body), listed: Self.names(in: Syntax(node.pattern)))
        }

        static func names(in pattern: Syntax) -> Swift::Set<Swift::String> {
            Swift::Set(
                pattern.tokens(viewMode: .sourceAccurate).compactMap { token in
                    if case .identifier(let name) = token.tokenKind { return name }
                    return nil
                }
            )
        }

        private mutating func visit(_ node: FunctionCallExprSyntax) {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                Self.iterating.contains(member.declName.baseName.text),
                node.arguments.first?.label?.text != "maximum",
                !Self.defaulted(node),
                !(member.base.map(Self.fixed) ?? false)
            else { return }
            for argument in node.arguments {
                if let closure = argument.expression.as(ClosureExprSyntax.self) { find(in: Syntax(closure)) }
            }
            if let closure = node.trailingClosure { find(in: Syntax(closure)) }
        }

        static func batched(_ sequence: ExprSyntax) -> Bool {
            guard let call = sequence.as(FunctionCallExprSyntax.self) else { return false }
            let name =
                call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                ?? call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text ?? ""
            return name.lowercased().contains("batch")
        }

        static func fixed(_ sequence: ExprSyntax) -> Bool {
            if sequence.is(ArrayExprSyntax.self) { return true }
            guard let member = sequence.as(MemberAccessExprSyntax.self) else { return false }
            if member.declName.baseName.text == "lazy", let base = member.base { return fixed(base) }
            return member.declName.baseName.text == "allCases"
        }

        static func defaulted(_ call: FunctionCallExprSyntax) -> Bool {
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

        private mutating func find(in body: Syntax, listed: Swift::Set<Swift::String> = []) {
            let finder = QueryFinder(listed: listed, module: module)
            for query in finder.queries(in: body) where seen.insert(query.positionAfterSkippingLeadingTrivia).inserted {
                queries.append(query)
            }
        }
    }

    extension QueryFinder {

        func queries(in body: Syntax) -> [Syntax] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: body, skipping: { $0.is(FunctionDeclSyntax.self) })
                .compactMap(query)
        }

        private func query(_ node: FunctionCallExprSyntax) -> Syntax? {
            if Lint.SQL.Read.isQuery(node), let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                !runsListed(node, member)
            {
                return Syntax(member.declName.baseName)
            }
            guard let helper = module.helper(node), helper.queries, !(helper.executesOnly && passesListed(node)) else {
                return nil
            }
            if let member = node.calledExpression.as(MemberAccessExprSyntax.self) {
                return Syntax(member.declName.baseName)
            }
            return node.calledExpression.as(DeclReferenceExprSyntax.self).map { Syntax($0.baseName) }
        }

        private func passesListed(_ node: FunctionCallExprSyntax) -> Bool {
            guard !listed.isEmpty else { return false }
            return node.arguments.contains { listed.contains(Self.root(of: $0.expression)) }
        }

        private func runsListed(_ node: FunctionCallExprSyntax, _ member: MemberAccessExprSyntax) -> Bool {
            guard member.declName.baseName.text == "execute", !listed.isEmpty else { return false }
            if let reference = member.base?.as(DeclReferenceExprSyntax.self), listed.contains(reference.baseName.text) {
                return true
            }
            guard let statement = node.arguments.first?.expression else { return false }
            return listed.contains(Self.root(of: ExprSyntax(statement)))
        }

        private static func root(of expression: ExprSyntax) -> Swift::String {
            var current = expression
            while true {
                if let access = current.as(MemberAccessExprSyntax.self), let base = access.base {
                    current = base
                    continue
                }
                if let call = current.as(FunctionCallExprSyntax.self) {
                    current = call.calledExpression
                    continue
                }
                if let reference = current.as(DeclReferenceExprSyntax.self) { return reference.baseName.text }
                return ""
            }
        }
    }
#endif
