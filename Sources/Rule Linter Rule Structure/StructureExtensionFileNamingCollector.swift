#if Command
    internal import Lint
    internal import Lint_Place
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    internal struct StructureExtensionFileNamingCollector {
        var extensions: [ExtensionDeclSyntax] = []
        var declared: [Swift::String] = []
        var others: [Swift::String] = []
        var conformances: [Structure.Named] = []
        var statics: [Structure.Named] = []

        init(_ node: SourceFileSyntax) {
            for item in Lint.Syntax.Conditional.statements(node.statements) {
                guard case .decl(let decl) = item.item else { continue }
                if let extensionDecl = decl.as(ExtensionDeclSyntax.self) {
                    extensions.append(extensionDecl)
                    let owner = structureExtensionFileNamingBaseKey(extensionDecl.extendedType)
                    adopt(extensionDecl.inheritanceClause, by: owner)
                    collect(extensionDecl.memberBlock, of: owner)
                    continue
                }
                if Lint.Scope.Declaration.type(decl) != nil { declare(decl, in: nil) }
            }
        }
    }

    internal func structureExtensionFileNamingStaticName(_ decl: DeclSyntax) -> Swift::String? {
        guard let modified = decl.asProtocol((any WithModifiersSyntax).self),
            modified.modifiers.contains(where: { [.keyword(.static), .keyword(.class)].contains($0.name.tokenKind) })
        else { return nil }
        if let variable = decl.as(VariableDeclSyntax.self),
            let pattern = variable.bindings.first?.pattern.as(IdentifierPatternSyntax.self)
        {
            return Lint.Syntax.Identifier.unescaped(pattern.identifier.text)
        }
        if let function = decl.as(FunctionDeclSyntax.self), case .identifier = function.name.tokenKind {
            return Lint.Syntax.Identifier.unescaped(function.name.text)
        }
        return nil
    }

    internal func structureExtensionFileNamingBaseKey(_ type: TypeSyntax) -> Swift::String {
        if type.is(OptionalTypeSyntax.self) { return "Optional" }
        if type.is(ArrayTypeSyntax.self) { return "Array" }
        if type.is(DictionaryTypeSyntax.self) { return "Dictionary" }
        return structureDottedName(of: type) ?? type.trimmedDescription
    }

    extension StructureExtensionFileNamingCollector {

        var hasPrimaryType: Swift::Bool { !declared.isEmpty }

        private mutating func declare(_ decl: DeclSyntax, in owner: Swift::String?) {
            guard let group = decl.asProtocol((any DeclGroupSyntax).self),
                let named = decl.asProtocol((any NamedDeclSyntax).self)
            else { return }
            let name = Lint.Syntax.Identifier.unescaped(named.name.text)
            let path = owner.map { "\($0).\(name)" } ?? name
            guard isPrimary(decl) else {
                others.append(path)
                return
            }
            declared.append(path)
            adopt(group.inheritanceClause, by: path)
            guard !decl.is(ProtocolDeclSyntax.self) else { return }
            collect(group.memberBlock, of: path)
        }

        private mutating func collect(_ block: MemberBlockSyntax, of owner: Swift::String) {
            for member in block.members {
                let decl = member.decl
                if Lint.Scope.Declaration.type(decl) != nil {
                    declare(decl, in: owner)
                } else if let alias = decl.as(TypeAliasDeclSyntax.self) {
                    others.append("\(owner).\(Lint.Syntax.Identifier.unescaped(alias.name.text))")
                } else if let name = structureExtensionFileNamingStaticName(decl) {
                    statics.append(Structure.Named(type: owner, name: name))
                }
            }
        }

        private mutating func adopt(_ clause: InheritanceClauseSyntax?, by owner: Swift::String) {
            guard let clause else { return }
            for inherited in clause.inheritedTypes {
                guard let name = structureDottedName(of: inherited.type) else { continue }
                conformances.append(Structure.Named(type: owner, name: Lint.Syntax.Identifier.unescaped(name)))
            }
        }
    }
#endif
