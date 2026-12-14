import Lint
internal import Linter_Rule_Scope
internal import Rule_Linter_Rule_Manifest
internal import SwiftParser
internal import SwiftSyntax

internal final class ProductExtensionVisitor: SyntaxVisitor {
    let contract: Swift::String
    var found: [ExtensionDeclSyntax] = []

    init(contract: Swift::String) {
        self.contract = contract
        super.init(viewMode: .sourceAccurate)
    }

    static func extensions(of contract: Swift::String, in file: SourceFileSyntax) -> [ExtensionDeclSyntax] {
        let visitor = ProductExtensionVisitor(contract: contract)
        visitor.walk(file)
        return visitor.found
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        let extended = node.extendedType.trimmedDescription
        if extended == contract || extended.hasSuffix("." + contract) { found.append(node) }
        return .skipChildren
    }
}
