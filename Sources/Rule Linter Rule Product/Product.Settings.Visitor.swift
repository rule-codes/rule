#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Product.Settings {
        internal struct Visitor {
            var targets: [Swift::String: Product.Settings] = [:]
            var global = Product.Settings()
            var languageModeSix = false

            init(in tree: some SyntaxProtocol) {
                Lint.Syntax.walk(in: tree) { node in
                    if let node = node.as(FunctionCallExprSyntax.self) {
                        call(node)
                    } else if let node = node.as(ForStmtSyntax.self) {
                        loop(node)
                    }
                    return .visitChildren
                }
            }

            private mutating func call(_ node: FunctionCallExprSyntax) {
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
            }

            private mutating func loop(_ node: ForStmtSyntax) {
                guard node.sequence.trimmedDescription == "package.targets" else { return }
                let condition = node.whereClause?.condition.trimmedDescription ?? ""
                guard condition.isEmpty || (condition.contains("target.type") && !condition.contains("name")) else {
                    return
                }
                let settings = Product.Settings(node.body)
                global.features.formUnion(settings.features)
                global.mainActor = global.mainActor || settings.mainActor
            }
        }
    }
#endif
