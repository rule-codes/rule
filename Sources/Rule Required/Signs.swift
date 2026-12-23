#if Command
    import Rule
    import SwiftParser
    import SwiftSyntax

    final class Signs: SyntaxVisitor {
        var expects = false
        var refuses = false
        var compares = false
        var tests = false

        override func visit(_ node: AttributeSyntax) -> SyntaxVisitorContinueKind {
            let name = node.attributeName.trimmedDescription.split(separator: ".").last
            if name == "Test" || name == "Suite" { tests = true }
            return .visitChildren
        }

        override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
            let name = node.macroName.text
            guard name == "expect" || name == "require" else { return .visitChildren }
            expects = true
            for argument in node.arguments {
                guard let sequence = argument.expression.as(SequenceExprSyntax.self) else { continue }
                let elements = Swift.Array(sequence.elements)
                for (index, element) in elements.enumerated() where element.as(BinaryOperatorExprSyntax.self)?.operator.text == "==" {
                    let sides = [index - 1, index + 1].filter(elements.indices.contains)
                    if sides.contains(where: { elements[$0].is(StringLiteralExprSyntax.self) || elements[$0].is(ArrayExprSyntax.self) }) { compares = true }
                }
            }
            return .visitChildren
        }

        override func visit(_ node: NilLiteralExprSyntax) -> SyntaxVisitorContinueKind {
            refuses = true
            return .visitChildren
        }

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            let called = node.calledExpression
            let name = called.as(DeclReferenceExprSyntax.self)?.baseName.text ?? called.as(MemberAccessExprSyntax.self)?.declName.baseName.text ?? ""
            if name.hasPrefix("expect") || name.hasPrefix("assert") || name == "confirmation" || called.trimmedDescription == "Issue.record" { expects = true }
            if name.contains("Snapshot") || name == "snapshot" {
                expects = true
                compares = true
            }
            return .visitChildren
        }
    }
#endif
