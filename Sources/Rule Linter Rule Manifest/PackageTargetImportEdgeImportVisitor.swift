#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    package import SwiftSyntax

    package struct PackageTargetImportEdgeImportVisitor {

        package private(set) var imports: [Swift::String: Swift::Int] = [:]

        package init(tree: some SyntaxProtocol, converter: SourceLocationConverter) {
            for node in Lint.Syntax.collect(ImportDeclSyntax.self, in: tree) {
                guard let first = node.path.first else { continue }
                let module = first.name.text
                if imports[module] == nil {
                    imports[module] = converter.location(for: node.positionAfterSkippingLeadingTrivia).line
                }
            }
        }
    }
#endif
