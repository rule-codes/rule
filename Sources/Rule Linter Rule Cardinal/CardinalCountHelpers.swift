public import Lint
internal import Linter_Rule_Scope
internal import SwiftOperators
internal import SwiftSyntax

extension Lint.Rule {
    public static let `count minus one` = Lint.Rule(
        id: "count minus one",
        default: .warning,
        suppression: .next,
        controls: [
            .init(
                id: "count minus one member access",
                source: "let last = values.count - 1",
                path: "Sources/Cardinal Consumer/MemberCount.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "count minus one different literal",
                source: "let remaining = values.count - 2",
                path: "Sources/Cardinal Consumer/CountMinusTwo.swift",
                expectation: .clean
            ),
            .init(
                id: "count minus one bare binding",
                source: "let count = limit\nlet last = count - 1",
                path: "Sources/Cardinal Consumer/BareCount.swift",
                expectation: .clean
            ),
            .init(
                id: "count minus one lookahead guard",
                source: "if index + 1 < values.count { use(values[index + 1]) }",
                path: "Sources/Cardinal Consumer/Lookahead.swift",
                expectation: .clean
            ),
            .init(
                id: "count minus one sum of literals",
                source: "let whole = values.count == 1 + 2 + 1",
                path: "Sources/Cardinal Consumer/LiteralSum.swift",
                expectation: .clean
            ),
        ],
        observe: Lint.Rule.measured { source, severity in
            let folded = OperatorTable.standardOperators.foldAll(
                source.tree,
                errorHandler: { _ in }
            )
            var matches: [Diagnostic.Record] = []
            Lint.Syntax.walk(in: folded) { syntax in
                guard let node = syntax.as(InfixOperatorExprSyntax.self),
                    let binOp = node.operator.as(BinaryOperatorExprSyntax.self)
                else {
                    return .visitChildren
                }
                let opText = binOp.operator.text
                let isMatch: Swift::Bool
                if opText == "-",
                    CardinalCountHelpers.isLiteralOne(node.rightOperand),
                    CardinalCountHelpers.isCountDerivedExpression(node.leftOperand)
                {
                    isMatch = true
                } else if opText == "==" || opText == "!=" {
                    isMatch =
                        (CardinalCountHelpers.isIndexPlusOne(node.leftOperand)
                            && CardinalCountHelpers.isCountDerivedExpression(node.rightOperand))
                        || (CardinalCountHelpers.isIndexPlusOne(node.rightOperand)
                            && CardinalCountHelpers.isCountDerivedExpression(node.leftOperand))
                } else {
                    isMatch = false
                }
                if isMatch {
                    matches.append(
                        source.record(
                            at: binOp.operator.positionAfterSkippingLeadingTrivia,
                            severity: severity,
                            identifier: "count minus one",
                            message: cardinalCountMinusOneMessage
                        )
                    )
                }
                return .visitChildren
            }
            return matches
        }
    )
}

@usableFromInline
internal let cardinalCountMinusOneMessage: Swift::String =
    "[count minus one] [INFRA-200]: `<expr>.count - 1` (or syntactic "
    + "equivalents — paren-wrap `(seq.count) - 1`, cast-outside `Double(seq.count) - 1`, "
    + "equality-flip `+ 1 == seq.count`, operand-reorder `seq.count - i - 1`) "
    + "indicates `count: Int` not `count: Cardinal` (the typed form would not compile). "
    + "Use `.subtract.saturating(.one)` / `.subtract.exact(.one)` / typed `count - .one` "
    + "per [INFRA-025], or for stdlib-Int sites where no typed surface is available "
    + "either (α) use the stdlib's named idiom for the concept (`indices.dropLast()`, "
    + "`.last`, `endIndex - 1`) or (β) escalate to supervisor and apply "
    + "`// swift-linter:disable:next count minus one` with a "
    + "`// REASON: <citation>` continuation."

private enum CardinalCountHelpers {
}

extension CardinalCountHelpers {

    static func isLiteralOne(_ expr: ExprSyntax) -> Bool {
        guard let lit = expr.as(IntegerLiteralExprSyntax.self) else { return false }
        return lit.literal.text == "1"
    }

    static func isComparisonOperator(_ text: Swift::String) -> Bool {
        switch text {
        case "<", "<=", "==", "!=", ">=", ">": return true
        default: return false
        }
    }

    static func isPlusOne(_ expr: ExprSyntax) -> Bool {
        guard let infix = expr.as(InfixOperatorExprSyntax.self),
            let binOp = infix.operator.as(BinaryOperatorExprSyntax.self),
            binOp.operator.text == "+"
        else { return false }
        return isLiteralOne(infix.leftOperand) || isLiteralOne(infix.rightOperand)
    }

    static func isIndexPlusOne(_ expr: ExprSyntax) -> Bool {
        guard let infix = expr.as(InfixOperatorExprSyntax.self),
            let binOp = infix.operator.as(BinaryOperatorExprSyntax.self),
            binOp.operator.text == "+"
        else { return false }
        if isLiteralOne(infix.rightOperand) {
            return !isCountDerivedExpression(infix.leftOperand) && !isLiteralSum(infix.leftOperand)
        }
        if isLiteralOne(infix.leftOperand) {
            return !isCountDerivedExpression(infix.rightOperand) && !isLiteralSum(infix.rightOperand)
        }
        return false
    }

    static func isLiteralSum(_ expr: ExprSyntax) -> Bool {
        let unwrapped = peelCountWrappers(expr)
        if unwrapped.is(IntegerLiteralExprSyntax.self) { return true }
        guard let infix = unwrapped.as(InfixOperatorExprSyntax.self),
            let binOp = infix.operator.as(BinaryOperatorExprSyntax.self),
            binOp.operator.text == "+"
        else { return false }
        return isLiteralSum(infix.leftOperand) && isLiteralSum(infix.rightOperand)
    }

    static func isCountDerivedExpression(_ expr: ExprSyntax) -> Bool {
        let unwrapped = peelCountWrappers(expr)
        if let member = unwrapped.as(MemberAccessExprSyntax.self),
            member.declName.baseName.text == "count"
        {
            return true
        }
        if let infix = unwrapped.as(InfixOperatorExprSyntax.self),
            let binOp = infix.operator.as(BinaryOperatorExprSyntax.self),
            binOp.operator.text == "-"
        {
            return isCountDerivedExpression(infix.leftOperand)
        }
        return false
    }

    static func peelCountWrappers(_ expr: ExprSyntax) -> ExprSyntax {
        var current = expr
        while true {
            if let tuple = current.as(TupleExprSyntax.self),
                tuple.elements.count == 1,
                let only = tuple.elements.first?.expression,
                tuple.elements.first?.label == nil
            {
                current = only
                continue
            }
            if let call = current.as(FunctionCallExprSyntax.self),
                call.arguments.count == 1,
                let onlyArg = call.arguments.first,
                onlyArg.label == nil,
                call.trailingClosure == nil
            {
                current = onlyArg.expression
                continue
            }
            break
        }
        return current
    }
}
