#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `declarative manifest` = Lint.Rule(.`declarative manifest`) { source in
            guard manifestIsPackageManifest(source.file.name.id, path: source.path.underlying, text: source.tree.description) else {
                return nil
            }
            let visitor = ManifestDeclarativeVisitor()
            visitor.scan(source.tree.statements)
            return visitor.sites
        }
    }

    internal final class ManifestDeclarativeVisitor {
        private(set) var sites: [Lint.Rule.Site] = []
    }

    private func manifestDeclarativeIsSettingsTail(_ loop: ForStmtSyntax) -> Swift::Bool {
        guard let sequence = loop.sequence.as(MemberAccessExprSyntax.self),
            let base = sequence.base?.as(DeclReferenceExprSyntax.self)
        else { return false }
        return base.baseName.text == "package" && sequence.declName.baseName.text == "targets"
    }

    private func manifestDeclarativeIsPackageAppend(_ expression: ExprSyntax) -> Swift::Bool {
        if let call = expression.as(FunctionCallExprSyntax.self),
            let member = call.calledExpression.as(MemberAccessExprSyntax.self),
            member.declName.baseName.text == "append"
        {
            return manifestDeclarativeIsPackageProperty(member.base)
        }
        if let infix = expression.as(InfixOperatorExprSyntax.self),
            let operation = infix.operator.as(BinaryOperatorExprSyntax.self),
            operation.operator.text == "+="
        {
            return manifestDeclarativeIsPackageProperty(infix.leftOperand)
        }
        if let sequence = expression.as(SequenceExprSyntax.self), sequence.elements.count == 3 {
            let elements = Swift::Array(sequence.elements)
            guard let operation = elements[1].as(BinaryOperatorExprSyntax.self), operation.operator.text == "+="
            else { return false }
            return manifestDeclarativeIsPackageProperty(elements[0])
        }
        return false
    }

    private func manifestDeclarativeIsPackageProperty(_ expression: ExprSyntax?) -> Swift::Bool {
        guard let member = expression?.as(MemberAccessExprSyntax.self),
            let base = member.base?.as(DeclReferenceExprSyntax.self)
        else { return false }
        return base.baseName.text == "package"
    }

    private func manifestDeclarativeKind(_ item: CodeBlockItemSyntax.Item) -> (name: Swift::String, construct: Swift::String?) {
        if item.is(ForStmtSyntax.self) || item.is(WhileStmtSyntax.self) || item.is(RepeatStmtSyntax.self) {
            return ("program", "a loop other than the settings tail")
        }
        if item.is(FunctionDeclSyntax.self) { return ("program", "a function") }
        if let extensionDecl = item.as(ExtensionDeclSyntax.self) {
            switch extensionDecl.extendedType.trimmedDescription {
            case "Target.Dependency", "PackageDescription.Target.Dependency": return ("target dependency extension", nil)
            case "String", "Swift.String": return ("string extension", nil)
            default: return ("program", "an extension")
            }
        }
        if item.is(DeclSyntax.self) { return ("program", "a declaration other than `let`") }
        return ("program", "top-level control flow or a computed statement")
    }

    extension ManifestDeclarativeVisitor {

        func scan(_ statements: CodeBlockItemListSyntax) {
            for statement in statements {
                let item = statement.item
                if item.is(ImportDeclSyntax.self) { continue }
                if let declaration = item.as(VariableDeclSyntax.self) {
                    guard declaration.bindingSpecifier.tokenKind == .keyword(.let) else {
                        record(Syntax(declaration), "program", construct: "a `var`")
                        continue
                    }
                    recordClosures(in: declaration)
                    continue
                }
                if let conditional = item.as(IfConfigDeclSyntax.self) {
                    for clause in conditional.clauses {
                        if case .statements(let nested) = clause.elements { scan(nested) }
                    }
                    continue
                }
                if let loop = item.as(ForStmtSyntax.self), manifestDeclarativeIsSettingsTail(loop) { continue }
                if let expression = item.as(ExprSyntax.self), manifestDeclarativeIsPackageAppend(expression) {
                    recordClosures(in: expression)
                    continue
                }
                let kind = manifestDeclarativeKind(item)
                record(Syntax(item), kind.name, construct: kind.construct)
            }
        }

        private func recordClosures(in node: some SyntaxProtocol) {
            Lint.Syntax.walk(in: node) { node in
                guard node.is(ClosureExprSyntax.self) else { return .visitChildren }
                record(node, "program", construct: "a closure")
                return .skipChildren
            }
        }

        private func record(_ node: Syntax, _ name: Swift::String, construct: Swift::String? = nil) {
            sites.append(Lint.Rule.Site(node, case: name, construct.map { ["construct": $0] } ?? [:]))
        }
    }
#endif
