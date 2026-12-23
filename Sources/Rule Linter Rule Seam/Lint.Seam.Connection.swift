#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftSyntax

    extension Lint.Seam {

        internal enum Connection {}
    }

    extension Lint.Seam.Connection {

        static let lifecycle: Swift::Set<Swift::String> = ["open", "migrate", "install"]

        static let witnessed: Swift::Set<Swift::String> = ["FetchKeyRequest", "SQLite.FetchKeyRequest", "SQLite.Transaction"]

        static let adapters: Swift::Set<Swift::String> = ["sqlite", "database"]
    }

    extension Lint.Seam.Connection {

        static func isPublic(_ node: FunctionDeclSyntax) -> Swift::Bool {
            let declared = access(node.modifiers)
            if let declared, declared != "public" && declared != "open" { return false }
            var isPublic = declared != nil
            var current = node.parent
            while let candidate = current {
                if let parent = candidate.as(ExtensionDeclSyntax.self) {
                    if declared == nil, access(parent.modifiers) == "public" { isPublic = true }
                } else if let modifiers = modifiers(of: candidate), !["public", "open"].contains(access(modifiers) ?? "") {
                    return false
                }
                current = candidate.parent
            }
            return isPublic
        }

        private static func modifiers(of node: Syntax) -> DeclModifierListSyntax? {
            Lint.Scope.Declaration.nominal(node)?.modifiers
        }

        private static func access(_ modifiers: DeclModifierListSyntax) -> Swift::String? {
            let levels: Swift::Set<Swift::String> = ["public", "open", "package", "internal", "fileprivate", "private"]
            return modifiers.first { levels.contains($0.name.text) && $0.detail == nil }?.name.text
        }

        static func takesConnection(_ node: FunctionDeclSyntax) -> Swift::Bool {
            node.signature.parameterClause.parameters.contains { parameter in
                Collector.found(in: parameter.type)
            }
        }

        static func isAdapter(_ node: FunctionDeclSyntax) -> Swift::Bool {
            guard node.modifiers.contains(where: { $0.name.text == "static" }),
                let returned = node.signature.returnClause?.type.trimmedDescription,
                returned == "Self" || returned == owner(of: node)
                    || returned == owner(of: node)?.split(separator: ".").last.map(Swift::String.init)
            else { return false }
            return node.signature.effectSpecifiers == nil || adapters.contains(node.name.text)
        }

        private static func owner(of node: FunctionDeclSyntax) -> Swift::String? {
            var current = node.parent
            while let candidate = current {
                if let parent = candidate.as(ExtensionDeclSyntax.self) { return parent.extendedType.trimmedDescription }
                if let parent = candidate.as(StructDeclSyntax.self) { return parent.name.text }
                if let parent = candidate.as(EnumDeclSyntax.self) { return parent.name.text }
                current = candidate.parent
            }
            return nil
        }

        static func isWitness(_ node: FunctionDeclSyntax) -> Swift::Bool {
            var current = node.parent
            while let candidate = current {
                let clause =
                    candidate.as(StructDeclSyntax.self)?.inheritanceClause ?? candidate.as(ClassDeclSyntax.self)?.inheritanceClause
                    ?? candidate.as(ExtensionDeclSyntax.self)?.inheritanceClause
                if let clause, clause.inheritedTypes.contains(where: { witnessed.contains($0.type.trimmedDescription) }) {
                    return true
                }
                current = candidate.parent
            }
            return false
        }

    }
#endif
