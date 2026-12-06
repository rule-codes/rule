internal import SwiftSyntax

/// Finds a product's own use of `NotificationCenter`: a post, a name defined, a distributed center, and an observer of
/// a name that is not the platform's own.
internal final class ProductNotificationVisitor: SyntaxVisitor {
    var found: [(position: AbsolutePosition, text: Swift::String)] = []
    /// Whether the file is in an adapter target, the only place that observes a system notification.
    let adapter: Swift::Bool

    init(adapter: Swift::Bool) {
        self.adapter = adapter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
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
        let own = names.contains(callee) || (Self.inName(node) && ["Self", ".init", "Self.init"].contains(callee))
        if own {
            found.append((node.positionAfterSkippingLeadingTrivia, "a notification name of its own"))
        } else if center, method == "post" {
            found.append((node.positionAfterSkippingLeadingTrivia, "`NotificationCenter` to post"))
        } else if center, ["addObserver", "notifications", "publisher"].contains(method ?? "") {
            let name =
                node.arguments.first { ["forName", "named", "for"].contains($0.label?.text ?? "") }
                ?? node.arguments.dropFirst().first { $0.label?.text == "name" }
            if !adapter || !(name.map { Self.system($0.expression) } ?? false) {
                found.append((node.positionAfterSkippingLeadingTrivia, "`NotificationCenter` to observe"))
            }
        }
        return .visitChildren
    }

    override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
        if node.baseName.text == "DistributedNotificationCenter" {
            found.append((node.positionAfterSkippingLeadingTrivia, "`DistributedNotificationCenter`"))
        }
        return .visitChildren
    }

    /// Whether `node` is inside `extension Notification.Name` or `extension NSNotification.Name`, where `Self("…")`
    /// defines a name.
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

    /// Whether `expression` names the platform's own notification: a member of a type of the platform's frameworks
    /// (`NS…`, `UI…`, `AV…`, `WK…`, `CK…`, `ProcessInfo`), or a member whose name starts that way.
    static func system(_ expression: ExprSyntax) -> Swift::Bool {
        let text = expression.trimmedDescription.drop { $0 == "." }
        return ["NS", "UI", "AV", "WK", "CK", "ProcessInfo", "Notification.Name.NS", "Notification.Name.UI"]
            .contains { text.hasPrefix($0) }
    }
}
