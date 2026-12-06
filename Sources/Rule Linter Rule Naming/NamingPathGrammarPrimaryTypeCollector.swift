import Lint
internal import SwiftSyntax

internal final class NamingPathGrammarPrimaryTypeCollector: SyntaxVisitor {
    var declaresPrimaryType: Swift::Bool = false
    var paths: Swift::Set<Swift::String> = []

    init() { super.init(viewMode: .sourceAccurate) }

    private func name(of decl: DeclSyntax) -> Swift::String? {
        let token: TokenSyntax
        if let d = decl.as(StructDeclSyntax.self) {
            token = d.name
        } else if let d = decl.as(EnumDeclSyntax.self) {
            token = d.name
        } else if let d = decl.as(ClassDeclSyntax.self) {
            token = d.name
        } else if let d = decl.as(ActorDeclSyntax.self) {
            token = d.name
        } else if let d = decl.as(ProtocolDeclSyntax.self) {
            token = d.name
        } else {
            return nil
        }
        return token.text.filter { $0 != "`" }
    }

    private func isPrimary(_ decl: DeclSyntax) -> Swift::Bool {
        if let classDecl = decl.as(ClassDeclSyntax.self) {
            return !Naming.Visitor.extends(classDecl.inheritanceClause)
        }
        return decl.is(StructDeclSyntax.self)
            || decl.is(EnumDeclSyntax.self)
            || decl.is(ActorDeclSyntax.self)
            || decl.is(ProtocolDeclSyntax.self)
    }

    override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
        for item in Lint.Syntax.Conditional.statements(node.statements) {
            guard case .decl(let decl) = item.item else { continue }
            if let extensionDecl = decl.as(ExtensionDeclSyntax.self) {
                let base = extensionDecl.extendedType.trimmedDescription.filter { $0 != "`" }
                for member in extensionDecl.memberBlock.members where isPrimary(member.decl) {
                    declaresPrimaryType = true
                    if let name = name(of: member.decl) { paths.insert("\(base).\(name)") }
                }
                continue
            }
            if isPrimary(decl) {
                declaresPrimaryType = true
                if let name = name(of: decl) { paths.insert(name) }
            }
        }
        return .skipChildren
    }
}
