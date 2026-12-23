#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    internal enum ProductExtensionVisitor {
    }

    extension ProductExtensionVisitor {
        static func extensions(of contract: Swift::String, in file: SourceFileSyntax) -> [ExtensionDeclSyntax] {
            var found: [ExtensionDeclSyntax] = []
            Lint.Syntax.walk(in: file) { node in
                guard let node = node.as(ExtensionDeclSyntax.self) else { return .visitChildren }
                let extended = node.extendedType.trimmedDescription
                if extended == contract || extended.hasSuffix("." + contract) { found.append(node) }
                return .skipChildren
            }
            return found
        }
    }
#endif
