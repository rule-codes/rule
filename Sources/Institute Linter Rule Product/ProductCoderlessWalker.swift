internal import SwiftSyntax

/// Finds a closure, a file address or `any Error` anywhere inside a written type.
internal final class ProductCoderlessWalker: SyntaxVisitor {
    var reason: Swift::String?

    override func visit(_ node: FunctionTypeSyntax) -> SyntaxVisitorContinueKind {
        reason = reason ?? "a closure"
        return .skipChildren
    }

    override func visit(_ node: SomeOrAnyTypeSyntax) -> SyntaxVisitorContinueKind {
        if node.constraint.trimmedDescription.split(separator: ".").last == "Error" { reason = reason ?? "`any Error`" }
        return .visitChildren
    }

    override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
        if ["URL", "FilePath"].contains(node.name.text) { reason = reason ?? "a file address" }
        return .visitChildren
    }

    override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
        if node.trimmedDescription == "File.Path" || node.trimmedDescription.hasSuffix("File.Path") {
            reason = reason ?? "a file address"
        }
        return .visitChildren
    }
}
