#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum ProductAmbientInputVisitor {
    }

    extension ProductAmbientInputVisitor {
        static func found(in tree: some SyntaxProtocol) -> [(position: AbsolutePosition, text: Swift::String)] {
            var found: [(position: AbsolutePosition, text: Swift::String)] = []
            Lint.Syntax.walk(in: tree) { node in
                if let node = node.as(FunctionCallExprSyntax.self) {
                    found += call(node)
                } else if let node = node.as(MemberAccessExprSyntax.self) {
                    let clocks = [
                        "Date", "Foundation.Date", "ContinuousClock", "SuspendingClock", "ContinuousClock.Instant",
                        "SuspendingClock.Instant",
                    ]
                    if node.declName.baseName.text == "now", let base = node.base?.trimmedDescription, clocks.contains(base) {
                        found.append((node.positionAfterSkippingLeadingTrivia, base + ".now"))
                    }
                } else if let node = node.as(DeclReferenceExprSyntax.self) {
                    if node.baseName.text == "SystemRandomNumberGenerator" {
                        found.append((node.positionAfterSkippingLeadingTrivia, "SystemRandomNumberGenerator"))
                    }
                } else if let node = node.as(IdentifierTypeSyntax.self) {
                    if node.name.text == "SystemRandomNumberGenerator" {
                        found.append((node.positionAfterSkippingLeadingTrivia, "SystemRandomNumberGenerator"))
                    }
                }
                return .visitChildren
            }
            return found
        }

        private static func call(_ node: FunctionCallExprSyntax) -> [(position: AbsolutePosition, text: Swift::String)] {
            var found: [(position: AbsolutePosition, text: Swift::String)] = []
            var callee = node.calledExpression.trimmedDescription
            if callee.hasSuffix(".init") { callee.removeLast(".init".count) }
            let made = ["Date", "UUID", "ContinuousClock", "SuspendingClock", "Foundation.Date", "Foundation.UUID"]
            if made.contains(callee), node.arguments.isEmpty, node.trailingClosure == nil {
                found.append((node.positionAfterSkippingLeadingTrivia, callee + "()"))
            }
            if callee == "Date" || callee == "Foundation.Date",
                node.arguments.first?.label?.text == "timeIntervalSinceNow"
            {
                found.append((node.positionAfterSkippingLeadingTrivia, "Date(timeIntervalSinceNow:)"))
            }
            let drawn = ["random", "randomElement", "shuffled", "shuffle"]
            if let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                drawn.contains(member.declName.baseName.text),
                !node.arguments.contains(where: { $0.label?.text == "using" })
            {
                let name = member.declName.baseName.text
                let labels = node.arguments.map { ($0.label?.text ?? "_") + ":" }.joined()
                found.append((node.positionAfterSkippingLeadingTrivia, "." + name + "(" + labels + ")"))
            }
            return found
        }

        static func judged(in test: some SyntaxProtocol) -> [(position: AbsolutePosition, text: Swift::String)] {
            let clocks = ["ContinuousClock", "SuspendingClock"]
            var found: [(position: AbsolutePosition, text: Swift::String)] = []
            Lint.Syntax.walk(in: test) { node in
                if let call = node.as(FunctionCallExprSyntax.self) {
                    if !Use.isOnlyText(ExprSyntax(call)) {
                        found += self.call(call).filter { !$0.text.hasPrefix("UUID") && !$0.text.hasPrefix("Foundation.UUID") }
                            .filter { input in !clocks.contains { input.text.hasPrefix($0) } }
                            .filter { !$0.text.hasPrefix(".random(") || Use.isStandardDraw(call) }
                    }
                } else if let member = node.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "now",
                    let base = member.base?.trimmedDescription, ["Date", "Foundation.Date"].contains(base)
                {
                    found.append((member.positionAfterSkippingLeadingTrivia, base + ".now"))
                } else if node.as(DeclReferenceExprSyntax.self)?.baseName.text == "SystemRandomNumberGenerator"
                    || node.as(IdentifierTypeSyntax.self)?.name.text == "SystemRandomNumberGenerator"
                {
                    found.append((node.positionAfterSkippingLeadingTrivia, "SystemRandomNumberGenerator"))
                }
                return .visitChildren
            }
            return found
        }

        static func read(in tree: some SyntaxProtocol) -> [(position: AbsolutePosition, text: Swift::String)] {
            var found: [(position: AbsolutePosition, text: Swift::String)] = []
            Lint.Syntax.walk(in: tree) { node in
                if let call = node.as(FunctionCallExprSyntax.self) {
                    let callee = call.calledExpression.trimmedDescription
                    if ["getenv", "Environment.read"].contains(callee), !Use.isChecked(ExprSyntax(call)) {
                        found.append((node.positionAfterSkippingLeadingTrivia, callee + "(…)"))
                    }
                } else if let member = node.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "environment",
                    member.base?.trimmedDescription.hasSuffix("ProcessInfo.processInfo") == true,
                    !Use.isChecked(ExprSyntax(member))
                {
                    found.append((node.positionAfterSkippingLeadingTrivia, member.trimmedDescription))
                }
                return .visitChildren
            }
            return found
        }
    }
#endif
