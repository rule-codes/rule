package import Lint
internal import Lint_Rule_Scope
package import SwiftSyntax

extension Lint.SQL {

    package enum Edge {}
}

extension Lint.SQL.Edge {

    package static let identifier: Swift::String = "sql edge"

    package static let executions: Swift::Set<Swift::String> = [
        "fetchAll", "fetchOne", "fetchCount", "fetchSet", "fetchCursor", "execute",
    ]

    package static let fetches: Swift::Set<Swift::String> = ["all", "one", "count", "page"]

    package static let edges: Swift::Set<Swift::String> = [
        "read", "write", "writeWithoutTransaction", "withRollback", "observe",
    ]

    package static let connections: Swift::Set<Swift::String> = ["db", "database", "connection"]

    package static let requests: [Swift::String: Swift::String] = ["FetchKeyRequest": "fetch", "Transaction": "run"]

    package static let builders: Swift::Set<Swift::String> = [
        "where", "select", "join", "leftJoin", "rightJoin", "fullJoin", "order", "group", "having", "limit", "distinct",
        "insert", "update", "delete", "upsert",
    ]

    package static let scope: Swift::String =
        "This rule checks every call of swift-sql's fetch.all, fetch.one, fetch.count or fetch.page, and of fetchAll, "
        + "fetchOne, fetchCount, fetchSet, fetchCursor or execute, whose first argument is an unlabelled name and whose receiver is rooted in a type "
        + "(`Letter.all.execute(db)`) or whose argument is `db`, `database` or `connection` "
        + "(`statement.execute(db)`), where an execute takes that one argument and no other, as swift-sql's does, so "
        + "an HTTP client's `execute(request, timeout:)` is none: it must sit lexically inside a closure passed to a database's "
        + "read, write, writeWithoutTransaction, withRollback or observe, inside the fetch(_:) of a "
        + "FetchKeyRequest or the run(_:) of a type conforming to something named Transaction (matched by "
        + "that last name only); and the statement it runs must be named, not built there with where, "
        + "select, join, order, insert, update or delete. Only `Tests/` and `Hosts/` at the package root, "
        + "`… Schema` targets (migrations) and executable targets (a `main.swift`) are not checked, nor a file that "
        + "imports no SQL module (SQL, SQL_…, …_SQL, SQLite…, …_SQLite, PostgreSQL…, ISO_9075…, StructuredQueries…)."

    package static func observe(
        _ source: borrowing Lint.Source.Parsed,
        severity: Diagnostic.Severity
    ) -> Lint.Rule.Observation {
        guard checks(source) else {
            return Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
        }
        let visitor = Visitor(in: source.tree)
        var findings: [Diagnostic.Record] = visitor.calls.map { call in
            let declaration = Lint.Scope.Declaration.identity(of: call)
            return Lint.Scope.record(
                at: call,
                in: source,
                severity: severity,
                identifier: identifier,
                message: "[sql edge]: `\(spelling(of: call))` runs inside `\(declaration)`, "
                    + "which is not an edge. \(scope) Fix: make `\(declaration)` return the swift-sql "
                    + "statement, and run it where the connection is opened (`database.read { db in "
                    + "try statement.fetch.all(db) }`) or in a FetchKeyRequest's fetch(_:) or SQLite.Transaction's run(_:)."
            )
        }
        if !Lint.Scope.Target.named(source.path, suffix: " SQL") {
            findings += visitor.built.map { call in
                Lint.Scope.record(
                    at: call,
                    in: source,
                    severity: severity,
                    identifier: identifier,
                    message: "[sql edge]: `\(spelling(of: call))` runs a statement built here. \(scope) "
                        + "Fix: name the statement as a static or function in the `… SQL` target, which cannot run it, "
                        + "and run that here."
                )
            }
        }
        return Lint.Rule.Observation(findings: findings, coverage: .measured)
    }

    package static let exempt: Swift::Set<Swift::String> = ["Tests", "Hosts"]

    package static func checks(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
        let directories = source.path.underlying.split(separator: "/", omittingEmptySubsequences: true).dropLast()
        if let first = directories.first, exempt.contains(Swift::String(first)) { return false }
        if Lint.Scope.Target.named(source.path, suffix: " Schema") { return false }
        guard imports(source.tree) else { return false }
        if let root = Lint.Rule.Scope.File.root(of: source), let target = Lint.Scope.Target.name(of: source.path),
            Lint.Rule.Scope.File.isFile(root + "/Sources/" + target + "/main.swift")
        {
            return false
        }
        return true
    }

    package static func imports(_ tree: SourceFileSyntax) -> Swift::Bool {
        imports(tree.statements)
    }

    package static func imports(_ statements: CodeBlockItemListSyntax) -> Swift::Bool {
        statements.contains { item in
            if let module = item.item.as(ImportDeclSyntax.self)?.path.first?.name.text { return isSQL(module) }
            guard let conditional = item.item.as(IfConfigDeclSyntax.self) else { return false }
            return conditional.clauses.contains { clause in
                guard case .statements(let nested)? = clause.elements else { return false }
                return imports(nested)
            }
        }
    }

    package static func isSQL(_ module: Swift::String) -> Swift::Bool {
        module == "SQL" || module.hasPrefix("SQL_") || module.hasSuffix("_SQL") || module.hasPrefix("SQLite")
            || module.hasSuffix("_SQLite") || module.hasPrefix("PostgreSQL") || module.hasPrefix("ISO_9075")
            || module.hasPrefix("StructuredQueries")
    }

    package static func isBuilt(_ member: MemberAccessExprSyntax) -> Swift::Bool {
        var current: ExprSyntax? = member.base
        while let expression = current {
            if let call = expression.as(FunctionCallExprSyntax.self) {
                if let callee = call.calledExpression.as(MemberAccessExprSyntax.self) {
                    if builders.contains(callee.declName.baseName.text) { return true }
                    current = callee.base
                } else {
                    current = nil
                }
            } else if let access = expression.as(MemberAccessExprSyntax.self) {
                current = access.base
            } else {
                current = nil
            }
        }
        return false
    }

    package static func receiver(of member: MemberAccessExprSyntax) -> ExprSyntax? {
        if executions.contains(member.declName.baseName.text) { return member.base }
        guard fetches.contains(member.declName.baseName.text),
            let view = member.base?.as(MemberAccessExprSyntax.self),
            view.declName.baseName.text == "fetch"
        else { return nil }
        return view.base
    }

    package static func spelling(of member: MemberAccessExprSyntax) -> Swift::String {
        let name = member.declName.baseName.text
        return executions.contains(name) ? name : "fetch." + name
    }

    package static func execution(of node: FunctionCallExprSyntax) -> MemberAccessExprSyntax? {
        guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
            let base = receiver(of: member),
            let first = node.arguments.first, first.label == nil,
            let argument = first.expression.as(DeclReferenceExprSyntax.self)
        else { return nil }
        guard isTypeRooted(base) || connections.contains(argument.baseName.text) else { return nil }
        guard member.declName.baseName.text != "execute" || takesOnlyItsFirstArgument(node) else { return nil }
        return member
    }

    static func takesOnlyItsFirstArgument(_ node: FunctionCallExprSyntax) -> Swift::Bool {
        node.arguments.count == 1 && node.trailingClosure == nil
    }

    static func isTypeRooted(_ expression: ExprSyntax) -> Swift::Bool {
        var current = expression
        while true {
            if let access = current.as(MemberAccessExprSyntax.self), let base = access.base {
                current = base
            } else if let call = current.as(FunctionCallExprSyntax.self) {
                current = call.calledExpression
            } else if let specialized = current.as(GenericSpecializationExprSyntax.self) {
                current = specialized.expression
            } else if let reference = current.as(DeclReferenceExprSyntax.self) {
                return reference.baseName.text.first?.isUppercase == true
            } else {
                return false
            }
        }
    }

    package static func isEdge(_ node: Syntax) -> Swift::Bool {
        var current: Syntax? = node.parent
        while let ancestor = current {
            if let closure = ancestor.as(ClosureExprSyntax.self), opensConnection(closure) {
                return true
            }
            if let function = ancestor.as(FunctionDeclSyntax.self), runsRequest(function) {
                return true
            }
            current = ancestor.parent
        }
        return false
    }

    static func opensConnection(_ closure: ClosureExprSyntax) -> Swift::Bool {
        var call: FunctionCallExprSyntax?
        if let direct = closure.parent?.as(FunctionCallExprSyntax.self) {
            call = direct
        } else if let argument = closure.parent?.as(LabeledExprSyntax.self),
            let list = argument.parent?.as(LabeledExprListSyntax.self)
        {
            call = list.parent?.as(FunctionCallExprSyntax.self)
        } else if let trailing = closure.parent?.as(MultipleTrailingClosureElementSyntax.self) {
            call = trailing.parent?.parent?.as(FunctionCallExprSyntax.self)
        }
        guard let member = call?.calledExpression.as(MemberAccessExprSyntax.self) else { return false }
        return edges.contains(member.declName.baseName.text)
    }

    static func runsRequest(_ function: FunctionDeclSyntax) -> Swift::Bool {
        guard function.signature.parameterClause.parameters.count == 1 else { return false }
        var current: Syntax? = function.parent
        while let ancestor = current {
            if Lint.Scope.Declaration.component(type: ancestor) != nil {
                return inherited(ancestor).contains { requests[Lint.Scope.Declaration.leaf($0.type)] == function.name.text }
            }
            current = ancestor.parent
        }
        return false
    }

    static func inherited(_ node: Syntax) -> [InheritedTypeSyntax] {
        let clause: InheritanceClauseSyntax? =
            node.as(StructDeclSyntax.self)?.inheritanceClause
            ?? node.as(ClassDeclSyntax.self)?.inheritanceClause
            ?? node.as(EnumDeclSyntax.self)?.inheritanceClause
            ?? node.as(ActorDeclSyntax.self)?.inheritanceClause
            ?? node.as(ExtensionDeclSyntax.self)?.inheritanceClause
        return clause.map { Swift::Array($0.inheritedTypes) } ?? []
    }
}

extension Lint.SQL.Edge {

}
