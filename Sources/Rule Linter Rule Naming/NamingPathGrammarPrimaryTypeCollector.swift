#if Command
    import Lint
    import Lint_Place
    internal import SwiftSyntax

    internal struct NamingPathGrammarPrimaryTypeCollector {
        var declaresPrimaryType: Swift::Bool = false
        var paths: Swift::Set<Swift::String> = []

        init(in tree: SourceFileSyntax) {
            for item in Lint.Syntax.Conditional.statements(tree.statements) {
                guard case .decl(let decl) = item.item else { continue }
                if let extensionDecl = decl.as(ExtensionDeclSyntax.self) {
                    let base = extensionDecl.extendedType.trimmedDescription.filter { $0 != "`" }
                    for member in extensionDecl.memberBlock.members where Self.isPrimary(member.decl) {
                        declaresPrimaryType = true
                        if let name = Self.name(of: member.decl) { paths.insert("\(base).\(name)") }
                    }
                    continue
                }
                if Self.isPrimary(decl) {
                    declaresPrimaryType = true
                    if let name = Self.name(of: decl) { paths.insert(name) }
                }
            }
        }
    }

    extension NamingPathGrammarPrimaryTypeCollector {
        private static func name(of decl: DeclSyntax) -> Swift::String? {
            Lint.Scope.Declaration.type(decl)?.name.text.filter { $0 != "`" }
        }

        private static func isPrimary(_ decl: DeclSyntax) -> Swift::Bool {
            if let classDecl = decl.as(ClassDeclSyntax.self) {
                return !Naming.Visitor.extends(classDecl.inheritanceClause)
            }
            return Lint.Scope.Declaration.type(decl) != nil
        }
    }
#endif
