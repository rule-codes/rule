#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftOperators
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `count minus one` = Lint.Rule(.`count minus one`, suppression: .next) { source in
            let folded = OperatorTable.standardOperators.foldAll(
                source.tree,
                errorHandler: { _ in }
            )
            var matches: [Lint.Rule.Site] = []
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
                    matches.append(Lint.Rule.Site(binOp.operator))
                }
                return .visitChildren
            }
            return matches
        }
    }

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
#endif
