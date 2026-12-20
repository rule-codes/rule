internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Naming.Witness {
    internal enum Census {}
}

extension Naming.Witness.Census {
    internal static func conformances(in tree: SourceFileSyntax) -> [Swift::String: [Swift::String]] {
        var conformances: [Swift::String: [Swift::String]] = [:]
        Lint.Syntax.walk(in: tree) { node in
            if node.is(ProtocolDeclSyntax.self) { return .skipChildren }
            let declaration: (name: Swift::String, clause: InheritanceClauseSyntax?)? =
                if let decl = node.as(StructDeclSyntax.self) {
                    (decl.name.text, decl.inheritanceClause)
                } else if let decl = node.as(EnumDeclSyntax.self) {
                    (decl.name.text, decl.inheritanceClause)
                } else if let decl = node.as(ClassDeclSyntax.self) {
                    (decl.name.text, decl.inheritanceClause)
                } else if let decl = node.as(ActorDeclSyntax.self) {
                    (decl.name.text, decl.inheritanceClause)
                } else if let decl = node.as(ExtensionDeclSyntax.self) {
                    (decl.extendedType.trimmedDescription, decl.inheritanceClause)
                } else {
                    nil
                }
            if let declaration {
                let paths = Naming.Witness.paths(declaration.clause)
                if !paths.isEmpty {
                    let leaf =
                        Naming.Witness.path(declaration.name).split(separator: ".").last.map(Swift::String.init)
                        ?? declaration.name
                    conformances[leaf, default: []].append(contentsOf: paths)
                }
            }
            return .visitChildren
        }
        return conformances
    }
}
