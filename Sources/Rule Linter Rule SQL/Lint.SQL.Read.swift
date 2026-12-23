#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftSyntax

    extension Lint.SQL {
        enum Read {}
    }

    extension Lint.SQL.Read {
        static let keeping: Swift::Set<Swift::String> = ["map", "compactMap", "flatMap", "lazy"]

        static let reducing: Swift::Set<Swift::String> = [
            "filter", "sorted", "sort", "first", "last", "contains", "max", "min", "reduce", "count", "prefix", "suffix",
            "dropFirst", "dropLast", "firstIndex", "lastIndex", "allSatisfy",
        ]

        static let shaping: Swift::Set<Swift::String> = ["filter", "prefix", "suffix", "dropFirst", "dropLast"]

        static let ordering: Swift::Set<Swift::String> = ["sorted", "reversed"]

        static func isDictionary(_ expression: ExprSyntax) -> Swift::Bool {
            if let reference = expression.as(DeclReferenceExprSyntax.self) { return reference.baseName.text == "Dictionary" }
            guard let member = expression.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "Dictionary",
                let base = member.base?.as(DeclReferenceExprSyntax.self)
            else { return false }
            return base.baseName.text == "Swift"
        }

        static func isReturningFetchAll(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            guard let all = call.calledExpression.as(MemberAccessExprSyntax.self), all.declName.baseName.text == "all",
                let fetch = all.base?.as(MemberAccessExprSyntax.self), fetch.declName.baseName.text == "fetch"
            else { return false }
            return writes(fetch.base)
        }

        static func isFetchAll(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            guard let all = call.calledExpression.as(MemberAccessExprSyntax.self), all.declName.baseName.text == "all",
                let fetch = all.base?.as(MemberAccessExprSyntax.self), fetch.declName.baseName.text == "fetch"
            else { return false }
            return !writes(fetch.base)
        }

        static func writes(_ statement: ExprSyntax?) -> Swift::Bool {
            var current = statement
            while let expression = current {
                if let call = expression.as(FunctionCallExprSyntax.self) {
                    current = call.calledExpression
                } else if let member = expression.as(MemberAccessExprSyntax.self) {
                    if member.declName.baseName.text == "returning" { return true }
                    current = member.base
                } else {
                    return false
                }
            }
            return false
        }

        static func isQuery(_ call: FunctionCallExprSyntax) -> Swift::Bool {
            guard let member = call.calledExpression.as(MemberAccessExprSyntax.self), member.base != nil else { return false }
            let name = member.declName.baseName.text
            switch name {
            case "all", "one", "count":
                return member.base?.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "fetch"

            case "fetchAll", "fetchOne":
                return true

            case "execute":
                return !call.arguments.isEmpty

            default:
                return false
            }
        }

        static func carried(_ expression: ExprSyntax, shaping only: Swift::Bool = false) -> (top: Syntax, reducer: TokenSyntax?) {
            var current = Syntax(expression)
            while let parent = current.parent {
                if parent.is(TryExprSyntax.self) || parent.is(AwaitExprSyntax.self) {
                    current = parent
                } else if let element = parent.as(LabeledExprSyntax.self), element.label == nil,
                    let list = element.parent?.as(LabeledExprListSyntax.self), list.count == 1,
                    let tuple = list.parent?.as(TupleExprSyntax.self)
                {
                    current = Syntax(tuple)
                } else if let member = parent.as(MemberAccessExprSyntax.self), member.base.map(Syntax.init) == current {
                    let name = member.declName.baseName.text
                    if (only ? shaping : reducing).contains(name) { return (current, member.declName.baseName) }
                    guard keeping.contains(name) || (only && ordering.contains(name)) else { return (current, nil) }
                    current =
                        if let call = member.parent?.as(FunctionCallExprSyntax.self),
                            call.calledExpression.as(MemberAccessExprSyntax.self) == member
                        {
                            Syntax(call)
                        } else {
                            Syntax(member)
                        }
                } else {
                    return (current, nil)
                }
            }
            return (current, nil)
        }

        static func loopFilter(over expression: Syntax) -> WhereClauseSyntax? {
            guard let loop = expression.parent?.as(ForStmtSyntax.self), loop.sequence.id == expression.id else { return nil }
            return loop.whereClause
        }

        static func bound(_ expression: Syntax) -> Swift::String? {
            guard let initializer = expression.parent?.as(InitializerClauseSyntax.self),
                let binding = initializer.parent?.as(PatternBindingSyntax.self),
                let pattern = binding.pattern.as(IdentifierPatternSyntax.self)
            else { return nil }
            return pattern.identifier.text
        }

        static func body(around node: Syntax) -> Syntax? {
            var current = node.parent
            while let candidate = current {
                if candidate.is(FunctionDeclSyntax.self) || candidate.is(InitializerDeclSyntax.self)
                    || candidate.is(AccessorDeclSyntax.self) || candidate.is(ClosureExprSyntax.self)
                    || candidate.is(DeinitializerDeclSyntax.self)
                {
                    return candidate
                }
                current = candidate.parent
            }
            return nil
        }
    }
#endif
