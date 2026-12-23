#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension `Testing Helpers` {
        struct Checks: Sendable {
            private(set) var direct: Swift::Bool = false
            private(set) var trivial: Swift::Bool = false
            private(set) var called: Swift::Set<Swift::String> = []

            init(in body: some SyntaxProtocol) {
                Lint.Syntax.walk(in: body) { node in
                    if let macro = node.asProtocol((any FreestandingMacroExpansionSyntax).self) {
                        expansion(macro)
                    } else if let call = node.as(FunctionCallExprSyntax.self) {
                        visit(call)
                    }
                    return .visitChildren
                }
            }
        }
    }

    extension `Testing Helpers`.Checks {
        private static let verbs: [Swift::String] = ["expect", "assert", "verify", "check", "require", "snapshot", "xctassert"]

        private mutating func expansion(_ macro: some FreestandingMacroExpansionSyntax) {
            let name = macro.macroName.text
            guard name == "expect" || name == "require" else {
                if Self.verbs.contains(where: name.lowercased().hasPrefix) { direct = true }
                return
            }
            guard macro.trailingClosure == nil, let first = macro.arguments.first, first.label == nil else {
                direct = true
                return
            }
            if Self.isTrivial(first.expression) { trivial = true } else { direct = true }
        }

        private mutating func visit(_ call: FunctionCallExprSyntax) {
            guard let names = TestingUntimedTestSignal.chain(call.calledExpression) else {
                if let member = call.calledExpression.as(MemberAccessExprSyntax.self) {
                    note(Lint.Syntax.Identifier.unescaped(member.declName.baseName.text))
                }
                return
            }
            let last = Lint.Syntax.Identifier.unescaped(names.last ?? "")
            let owner = names.dropLast().last ?? ""
            if owner == "Issue" && last == "record" || last == "confirmation" { direct = true }
            if names.contains(where: { $0 == "Law" || $0.hasSuffix("Laws") || $0.contains("Laws.") || $0.contains("Law.") }) {
                direct = true
            }
            note(last)
        }

        private mutating func note(_ name: Swift::String) {
            if Self.verbs.contains(where: name.lowercased().hasPrefix) { direct = true }
            called.insert(name)
        }

        static func isTrivial(_ expression: ExprSyntax) -> Swift::Bool {
            if let tuple = expression.as(TupleExprSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first {
                return isTrivial(only.expression)
            }
            let names = expression.tokens(viewMode: .sourceAccurate).contains { token in
                switch token.tokenKind {
                case .identifier, .dollarIdentifier, .keyword(.self), .keyword(.Self), .keyword(.nil), .pound: true
                default: false
                }
            }
            if !names { return true }
            guard let sides = sides(of: expression), sides.left == sides.right else { return false }
            return !Lint.Syntax.contains(FunctionCallExprSyntax.self, in: expression)
                && !Lint.Syntax.contains(MacroExpansionExprSyntax.self, in: expression)
        }

        private static func sides(of expression: ExprSyntax) -> (left: Swift::String, right: Swift::String)? {
            guard let sequence = expression.as(SequenceExprSyntax.self) else { return nil }
            let elements = Swift::Array(sequence.elements)
            let comparisons = elements.indices.filter { index in
                guard let text = elements[index].as(BinaryOperatorExprSyntax.self)?.operator.text else { return false }
                return ["==", "!=", "<=", ">=", "===", "<", ">"].contains(text)
            }
            guard comparisons.count == 1, let middle = comparisons.first,
                !elements.contains(where: { ["&&", "||"].contains($0.as(BinaryOperatorExprSyntax.self)?.operator.text) })
            else { return nil }
            return (
                elements[..<middle].map(\.trimmedDescription).joined(separator: " "),
                elements[(middle + 1)...].map(\.trimmedDescription).joined(separator: " ")
            )
        }
    }
#endif
