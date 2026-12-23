package import Lint
internal import Lint_Rule_Scope
package import SwiftSyntax

extension Lint.SQL {

    package enum Edge {}
}

extension Lint.SQL.Edge {

    package static let executions: Swift::Set<Swift::String> = [
        "fetchAll", "fetchOne", "fetchCount", "fetchSet", "fetchCursor", "execute",
    ]

    package static let fetches: Swift::Set<Swift::String> = ["all", "one", "count", "page"]

    package static let edges: Swift::Set<Swift::String> = [
        "read", "write", "writeWithoutTransaction", "withRollback", "observe",
    ]

    package static let connections: Swift::Set<Swift::String> = ["db", "database", "connection"]

    package static let requests: [Swift::String: (function: Swift::String, parameters: Swift::Int)] = [
        "FetchKeyRequest": ("fetch", 1), "Transaction": ("run", 1), "Reading": ("answer", 3), "Writing": ("answer", 3),
    ]

    package static let builders: Swift::Set<Swift::String> = [
        "where", "select", "join", "leftJoin", "rightJoin", "fullJoin", "order", "group", "having", "limit", "distinct",
        "insert", "update", "delete", "upsert",
    ]

    package static func sites(in source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site]? {
        if let root = Lint.Rule.Scope.File.root(of: source), let target = Lint.Scope.Target.name(of: source.path),
            Lint.Rule.Scope.File.isFile(root + "/Sources/" + target + "/main.swift")
        {
            return nil
        }
        let visitor = Visitor(in: source.tree)
        let calls = visitor.calls.map { call in
            let declaration = Lint.Scope.Declaration.identity(of: call)
            return Lint.Rule.Site(
                call,
                found: "`\(spelling(of: call))` runs inside `\(declaration)`, which does not open the connection.",
                fix: "make `\(declaration)` return the statement, and run it where the connection is opened "
                    + "(`database.read { db in try statement.fetch.all(db) }`), in the `answer(_:_:in:)` of a SQL.Reading "
                    + "or SQL.Writing, in a FetchKeyRequest's `fetch(_:)` or in a Transaction's `run(_:)`."
            )
        }
        guard !Lint.Scope.Target.named(source.path, suffix: " SQL") else { return calls }
        return calls
            + visitor.built.map { call in
                Lint.Rule.Site(
                    call,
                    found: "`\(spelling(of: call))` runs a statement built here.",
                    fix: "name the statement as a static or function in the `… SQL` target, which cannot run it, "
                        + "and run that here."
                )
            }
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
        let parameters = function.signature.parameterClause.parameters.count
        var current: Syntax? = function.parent
        while let ancestor = current {
            if Lint.Scope.Declaration.component(type: ancestor) != nil {
                return inherited(ancestor).contains { type in
                    guard let request = requests[Lint.Scope.Declaration.leaf(type.type)] else { return false }
                    return request.function == function.name.text && request.parameters == parameters
                }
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
