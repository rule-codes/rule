internal import Lint
internal import Rule_Linter_Rule_Manifest
internal import SwiftSyntax

internal final class StructureExtensionFileNamingCollector: SyntaxVisitor {
    var extensions: [ExtensionDeclSyntax] = []
    var hasPrimaryType: Swift::Bool = false

    init() { super.init(viewMode: .sourceAccurate) }

    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        for item in Lint.Syntax.Conditional.statements(node.statements) {
            guard case .decl(let decl) = item.item else { continue }
            if let extensionDecl = decl.as(ExtensionDeclSyntax.self) {
                extensions.append(extensionDecl)
                for member in extensionDecl.memberBlock.members
                where structureExtensionFileNamingIsPrimaryTypeDecl(member.decl) {
                    hasPrimaryType = true
                }
                continue
            }
            if structureExtensionFileNamingIsPrimaryTypeDecl(decl) {
                hasPrimaryType = true
            }
        }
        return .skipChildren
    }
}
