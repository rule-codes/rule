internal import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
internal import SwiftSyntax

internal func manifestParentPackageName(_ filePath: Swift::String) -> Swift::String? {
    guard let parent = manifestParentManifestPath(filePath),
        Lint.Scope.File.isFile(parent),
        let text = Lint.Scope.File.text(at: parent)
    else { return nil }
    let visitor = ManifestPackageNameVisitor(viewMode: .sourceAccurate)
    visitor.walk(Parser.parse(source: text))
    return visitor.name
}

internal func manifestParentManifestPath(_ filePath: Swift::String) -> Swift::String? {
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

internal final class ManifestPackageNameVisitor: SyntaxVisitor {
    var name: Swift::String?

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        guard name == nil,
            node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Package",
            let argument = node.arguments.first(where: { $0.label?.text == "name" }),
            let literal = argument.expression.as(StringLiteralExprSyntax.self)
        else { return .visitChildren }
        name = manifestStringLiteralText(literal)
        return .skipChildren
    }
}
