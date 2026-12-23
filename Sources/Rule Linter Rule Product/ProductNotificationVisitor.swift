#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum ProductNotificationVisitor {
    }

    extension ProductNotificationVisitor {
        static func found(
            in tree: some SyntaxProtocol,
            adapter: Swift::Bool
        ) -> [(position: AbsolutePosition, text: Swift::String)] {
            var found: [(position: AbsolutePosition, text: Swift::String)] = []
            Lint.Syntax.walk(in: tree) { node in
                if let node = node.as(FunctionCallExprSyntax.self) {
                    if let text = call(node, adapter: adapter) { found.append((node.positionAfterSkippingLeadingTrivia, text)) }
                } else if let node = node.as(DeclReferenceExprSyntax.self), node.baseName.text == "DistributedNotificationCenter" {
                    found.append((node.positionAfterSkippingLeadingTrivia, "`DistributedNotificationCenter`"))
                }
                return .visitChildren
            }
            return found
        }

        private static func call(_ node: FunctionCallExprSyntax, adapter: Swift::Bool) -> Swift::String? {
            let callee = node.calledExpression.trimmedDescription
            let member = node.calledExpression.as(MemberAccessExprSyntax.self)
            let method = member?.declName.baseName.text
            let named = member?.base?.trimmedDescription.contains("NotificationCenter") ?? false
            let first = node.arguments.first?.label?.text
            let signature =
                (method == "post" && first == "name") || (method == "addObserver" && first == "forName")
                || (method == "notifications" && first == "named")
                || (method == "addObserver" && node.arguments.contains { $0.label?.text == "selector" })
            let center = named || (member?.base != nil && signature)
            let names = ["Notification.Name", "NSNotification.Name", "Foundation.Notification.Name"]
            let own = names.contains(callee) || (inName(node) && ["Self", ".init", "Self.init"].contains(callee))
            if own {
                return "a notification name of its own"
            } else if center, method == "post" {
                return "`NotificationCenter` to post"
            } else if center, ["addObserver", "notifications", "publisher"].contains(method ?? "") {
                let name =
                    node.arguments.first { ["forName", "named", "for"].contains($0.label?.text ?? "") }
                    ?? node.arguments.dropFirst().first { $0.label?.text == "name" }
                if !adapter || !(name.map { system($0.expression) } ?? false) {
                    return "`NotificationCenter` to observe"
                }
            }
            return nil
        }

        static func inName(_ node: some SyntaxProtocol) -> Swift::Bool {
            var parent = node.parent
            while let current = parent {
                if let extensionDecl = current.as(ExtensionDeclSyntax.self) {
                    let extended = extensionDecl.extendedType.trimmedDescription
                    return ["Notification.Name", "NSNotification.Name", "Foundation.Notification.Name"].contains(extended)
                }
                parent = current.parent
            }
            return false
        }

        static func system(_ expression: ExprSyntax) -> Swift::Bool {
            let text = expression.trimmedDescription.drop { $0 == "." }
            return ["NS", "UI", "AV", "WK", "CK", "ProcessInfo", "Notification.Name.NS", "Notification.Name.UI"]
                .contains { text.hasPrefix($0) }
        }
    }
#endif
