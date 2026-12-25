#if Command
    internal import Path
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax
    internal import Lint_Rule_Package

    internal func manifestParentPackageName(_ file: Path::Path) -> Swift::String? {
        guard let parent = manifestParentManifestPath(file),
            Lint.Rule.Scope.File.isFile(parent),
            let text = Lint.Rule.Scope.File.text(at: parent)
        else { return nil }
        return manifestPackageName(in: Parser.parse(source: text))
    }

    internal func manifestParentManifestPath(_ file: Path::Path) -> Swift::String? {
        let filePath = file.portable
        let path = Swift::String(filePath.map { $0 == "\\" ? "/" : $0 })
        let rooted = path.hasPrefix("/")
        var folder = path.split(separator: "/", omittingEmptySubsequences: true).dropLast().filter { $0 != "." }
        if let last = folder.last, last != ".." {
            folder.removeLast()
        } else if rooted {
            return nil
        } else {
            folder.append("..")
        }
        return (rooted ? "/" : "") + (folder + ["Package.swift"]).joined(separator: "/")
    }

    internal func manifestPackageName(in tree: some SyntaxProtocol) -> Swift::String? {
        Lint.Syntax.first(
            FunctionCallExprSyntax.self,
            in: tree,
            where: { node in
                node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Package"
                    && node.arguments.first(where: { $0.label?.text == "name" })?.expression.as(StringLiteralExprSyntax.self)
                        .flatMap(\.content) != nil
            }
        )
        .flatMap { node in
            node.arguments.first(where: { $0.label?.text == "name" })?.expression.as(StringLiteralExprSyntax.self)
                .flatMap(\.content)
        }
    }
#endif
