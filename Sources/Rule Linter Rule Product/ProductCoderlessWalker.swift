#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum ProductCoderlessWalker {
    }

    extension ProductCoderlessWalker {
        static func reason(in type: some SyntaxProtocol) -> Swift::String? {
            var reason: Swift::String?
            Lint.Syntax.walk(in: type) { node in
                if node.is(FunctionTypeSyntax.self) {
                    reason = reason ?? "a closure"
                    return .skipChildren
                }
                if let node = node.as(SomeOrAnyTypeSyntax.self),
                    node.constraint.trimmedDescription.split(separator: ".").last == "Error"
                {
                    reason = reason ?? "`any Error`"
                } else if let node = node.as(IdentifierTypeSyntax.self), ["URL", "FilePath"].contains(node.name.text) {
                    reason = reason ?? "a file address"
                } else if let node = node.as(MemberTypeSyntax.self),
                    node.trimmedDescription == "File.Path" || node.trimmedDescription.hasSuffix("File.Path")
                {
                    reason = reason ?? "a file address"
                }
                return .visitChildren
            }
            return reason
        }
    }
#endif
