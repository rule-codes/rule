internal import SwiftSyntax

extension Product.Settings {
    /// What a manifest's Swift settings say about isolation: per target, in a loop over every target, and the package's
    /// language modes.
    internal final class Visitor: SyntaxVisitor {
        var targets: [Swift::String: Product.Settings] = [:]
        var global = Product.Settings()
        var languageModeSix = false

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            let callee =
                node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                ?? node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text
            if callee == "Package", let modes = node.arguments.first(where: { $0.label?.text == "swiftLanguageModes" }) {
                languageModeSix = modes.expression.trimmedDescription.contains(".v6")
            }
            if ["target", "executableTarget", "testTarget"].contains(callee ?? ""),
                let name = node.arguments.first(where: { $0.label?.text == "name" })?.expression
                    .as(StringLiteralExprSyntax.self)?.segments.trimmedDescription,
                let swiftSettings = node.arguments.first(where: { $0.label?.text == "swiftSettings" })
            {
                targets[name] = Product.Settings(swiftSettings.expression)
            }
            return .visitChildren
        }

        override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
            guard node.sequence.trimmedDescription == "package.targets" else { return .visitChildren }
            let condition = node.whereClause?.condition.trimmedDescription ?? ""
            guard condition.isEmpty || (condition.contains("target.type") && !condition.contains("name")) else {
                return .visitChildren
            }
            let settings = Product.Settings(node.body)
            global.features.formUnion(settings.features)
            global.mainActor = global.mainActor || settings.mainActor
            return .visitChildren
        }
    }
}
