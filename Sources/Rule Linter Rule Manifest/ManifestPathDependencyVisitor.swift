#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `path dependency` = Lint.Rule(.`path dependency`) { source in
            guard manifestIsPackageManifest(source.file.name.id, path: source.path.underlying, text: source.tree.description) else {
                return nil
            }
            let parentPackageName = manifestParentPackageName(source.file.name.id)
            let visitor = ManifestPathDependencyVisitor(
                nestedTestManifest: manifestIsNestedTestManifest(source.file.name.id),
                parentPackageName: parentPackageName,
                filmSiblingName: manifestFilmSiblingName(tree: source.tree, parentPackageName: parentPackageName)
            )
            return visitor.sites(in: source.tree)
        }
    }

    internal func manifestFilmSiblingName(tree: SourceFileSyntax, parentPackageName: Swift::String?) -> Swift::String? {
        guard let parentPackageName else { return nil }
        guard manifestPackageName(in: tree) == parentPackageName + "-film" else { return nil }
        return parentPackageName + "-app"
    }

    internal func manifestIsNestedTestManifest(_ filePath: Swift::String) -> Swift::Bool {
        let components = filePath.split(separator: "/", omittingEmptySubsequences: true)
        return components.last == "Package.swift"
            && components.dropLast().last == "Tests"
    }

    internal struct ManifestPathDependencyVisitor {
        let nestedTestManifest: Swift::Bool
        let parentPackageName: Swift::String?
        let filmSiblingName: Swift::String?
    }

    extension ManifestPathDependencyVisitor {

        func sites(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree, where: isPathDependency).map { Lint.Rule.Site($0) }
        }

        private func isPathDependency(_ node: FunctionCallExprSyntax) -> Swift::Bool {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self),
                member.declName.baseName.text == "package",
                let path = node.arguments.first(where: { $0.label?.text == "path" })
            else { return false }
            return !(nestedTestManifest && isParent(path.expression))
                && !(isParent(path.expression) && namesParent(node))
                && !namesFilmSibling(node, path: path.expression)
        }

        private func namesParent(_ node: FunctionCallExprSyntax) -> Swift::Bool {
            guard let parentPackageName,
                let argument = node.arguments.first(where: { $0.label?.text == "name" }),
                let literal = argument.expression.as(StringLiteralExprSyntax.self)
            else { return false }
            return manifestStringLiteralText(literal) == parentPackageName
        }

        private func namesFilmSibling(_ node: FunctionCallExprSyntax, path: ExprSyntax) -> Swift::Bool {
            guard let filmSiblingName,
                let argument = node.arguments.first(where: { $0.label?.text == "name" }),
                let name = argument.expression.as(StringLiteralExprSyntax.self),
                let path = path.as(StringLiteralExprSyntax.self)
            else { return false }
            return manifestStringLiteralText(name) == filmSiblingName
                && manifestStringLiteralText(path) == "../" + filmSiblingName
        }

        private func isParent(_ expression: ExprSyntax) -> Swift::Bool {
            guard let literal = expression.as(StringLiteralExprSyntax.self) else { return false }
            return manifestStringLiteralText(literal) == ".."
        }
    }
#endif
