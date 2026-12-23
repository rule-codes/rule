#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `testable import` = Lint.Rule(.`testable import`, default: .note) { source in
            guard Manifest.Test(source) != nil else { return [] }
            return Lint.Syntax.collect(ImportDeclSyntax.self, in: source.tree).compactMap { node in
                let written = node.attributes.compactMap { element -> Swift::String? in
                    guard case .attribute(let attribute) = element else { return nil }
                    return attribute.attributeName.trimmedDescription
                }
                guard let attribute = ["testable", "_spi"].first(where: written.contains) else { return nil }
                return Lint.Rule.Site(node, case: "import", ["attribute": attribute, "module": node.path.trimmedDescription])
            }
        }
    }
#endif
