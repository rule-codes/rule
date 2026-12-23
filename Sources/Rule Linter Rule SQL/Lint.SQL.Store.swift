#if Command
    package import Lint
    package import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Lint.SQL {

        package enum Store {}
    }

    extension Lint.SQL.Store {

        package static let transactions: Swift::Set<Swift::String> = ["read", "write", "writeWithoutTransaction"]

        package static let witnesses: Swift::Set<Swift::String> = ["self.init", "Self", "Self.init"]

        package static func sites(in source: borrowing Lint.Source.Parsed) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(InitializerDeclSyntax.self, in: source.tree)
                .filter(byHand)
                .map { Lint.Rule.Site($0.initKeyword) }
        }

        static func byHand(_ initializer: InitializerDeclSyntax) -> Swift::Bool {
            guard let body = initializer.body else { return false }
            let databases = Swift::Set(
                initializer.signature.parameterClause.parameters
                    .filter { $0.type.trimmedDescription.contains("Database") }
                    .map { ($0.secondName ?? $0.firstName).text }
            )
            guard !databases.isEmpty else { return false }
            return Lint.Syntax.collect(FunctionCallExprSyntax.self, in: body).contains { call in
                guard witnesses.contains(call.calledExpression.trimmedDescription) else { return false }
                let answers = closures(of: call)
                return !answers.isEmpty && answers.allSatisfy { isOneTransaction($0, over: databases) }
            }
        }

        static func closures(of call: FunctionCallExprSyntax) -> [ClosureExprSyntax] {
            var closures = call.arguments.compactMap { $0.expression.as(ClosureExprSyntax.self) }
            if let trailing = call.trailingClosure { closures.append(trailing) }
            closures += call.additionalTrailingClosures.map(\.closure)
            return closures
        }

        static func isOneTransaction(_ answer: ClosureExprSyntax, over parameters: Swift::Set<Swift::String>) -> Swift::Bool {
            let opened = Lint.Syntax.collect(OptionalBindingConditionSyntax.self, in: answer).compactMap { binding -> Swift::String? in
                guard let value = binding.initializer?.value, isOpening(value, of: parameters) else { return nil }
                return binding.pattern.trimmedDescription
            }
            let databases = parameters.union(opened)
            let transactions = Lint.Syntax.collect(FunctionCallExprSyntax.self, in: answer).filter { isTransaction($0, on: databases) }
            guard transactions.count == 1 else { return false }
            guard !Lint.Syntax.collect(ForStmtSyntax.self, in: answer).contains(where: { $0.awaitKeyword != nil }) else {
                return false
            }
            return Lint.Syntax.collect(AwaitExprSyntax.self, in: answer).allSatisfy { suspension in
                waitsForTheDatabase(suspension.expression, databases, parameters)
            }
        }

        static func waitsForTheDatabase(
            _ expression: ExprSyntax,
            _ databases: Swift::Set<Swift::String>,
            _ parameters: Swift::Set<Swift::String>
        ) -> Swift::Bool {
            if let access = expression.as(MemberAccessExprSyntax.self), let base = access.base {
                return waitsForTheDatabase(base, databases, parameters)
            }
            guard let call = call(under: expression) else { return false }
            if isTransaction(call, on: databases) || isOpening(ExprSyntax(call), of: parameters) { return true }
            return waitsForTheDatabase(call.calledExpression, databases, parameters)
        }

        static func call(under expression: ExprSyntax) -> FunctionCallExprSyntax? {
            if let attempt = expression.as(TryExprSyntax.self) { return call(under: attempt.expression) }
            if let suspension = expression.as(AwaitExprSyntax.self) { return call(under: suspension.expression) }
            return expression.as(FunctionCallExprSyntax.self)
        }

        static func isOpening(_ expression: ExprSyntax, of parameters: Swift::Set<Swift::String>) -> Swift::Bool {
            guard let call = call(under: expression),
                let callee = call.calledExpression.as(DeclReferenceExprSyntax.self)
            else { return false }
            return parameters.contains(callee.baseName.text)
        }

        static func isTransaction(_ call: FunctionCallExprSyntax, on databases: Swift::Set<Swift::String>) -> Swift::Bool {
            guard let member = call.calledExpression.as(MemberAccessExprSyntax.self),
                let base = member.base?.as(DeclReferenceExprSyntax.self)
            else { return false }
            return transactions.contains(member.declName.baseName.text) && databases.contains(base.baseName.text)
        }
    }
#endif
