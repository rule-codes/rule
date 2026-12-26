#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Break {
        struct Declaration {
            let node: Syntax
            let isPublic: Swift.Bool
            let path: [Swift.String]
        }
    }

    extension Rule.Break.Declaration {
        init?(holding node: some SyntaxProtocol) {
            var member: Syntax?
            var path: [Swift.String] = []
            var current: Syntax? = Syntax(node)
            while let node = current {
                if Self.modifiers(of: node) != nil, Self.isMember(node) { member = node }
                if let name = Self.name(of: node) { path.append(name) }
                current = node.parent
            }
            guard let member, let modifiers = Self.modifiers(of: member) else { return nil }
            self.init(node: member, isPublic: Self.isExposed(member, modifiers), path: path.reversed())
        }

        var names: [Swift.String] {
            node.as(VariableDeclSyntax.self)?.bindings.map(\.pattern.trimmedDescription) ?? []
        }

        var title: Swift.String {
            let own =
                node.as(FunctionDeclSyntax.self).map { [$0.name.text] } ?? node.as(InitializerDeclSyntax.self).map { _ in ["init"] }
                ?? node.as(SubscriptDeclSyntax.self).map { _ in ["subscript"] } ?? node.as(DeinitializerDeclSyntax.self).map { _ in ["deinit"] }
                ?? names
            return (path + own).joined(separator: ".")
        }

        var tokens: Swift.String {
            node.tokens(viewMode: .sourceAccurate).map(\.text).joined(separator: " ")
        }

        static func isAside(around node: some SyntaxProtocol, in uses: Rule.Break.Uses, own: Rule.Break.Uses) -> Swift.Bool {
            var current: Syntax? = Syntax(node)
            while let node = current {
                if let variable = node.as(VariableDeclSyntax.self), isAside(variable, in: isPrivate(variable) ? own : uses) { return true }
                current = node.parent
            }
            return false
        }

        static func isEstimate(around node: some SyntaxProtocol, _ fallback: Swift.String) -> Swift.Bool {
            fallback == "0" && Self(holding: node)?.names == ["underestimatedCount"]
        }

        private static func isAside(_ variable: VariableDeclSyntax, in uses: Rule.Break.Uses) -> Swift.Bool {
            guard let name = name(of: variable) else { return false }
            if let block = variable.parent?.parent?.as(CodeBlockItemListSyntax.self), block.parent?.is(SourceFileSyntax.self) != true {
                return Rule.Break.Uses(in: Syntax(block)).isAside(name)
            }
            return !isShared(variable) && uses.isAside(name)
        }

        static func name(of variable: VariableDeclSyntax) -> Swift.String? {
            variable.bindings.count == 1 ? variable.bindings.first?.pattern.as(IdentifierPatternSyntax.self)?.identifier.text : nil
        }

        static func isPrivate(_ declared: some SyntaxProtocol) -> Swift.Bool {
            modifiers(of: Syntax(declared))?.contains { $0.detail == nil && $0.name.tokenKind == .keyword(.private) } == true
        }

        static func isShared(_ declared: some SyntaxProtocol) -> Swift.Bool {
            let shared: [TokenKind] = [.keyword(.public), .keyword(.open), .keyword(.package)]
            var current: Syntax? = Syntax(declared)
            while let node = current {
                let modifiers = node.as(ExtensionDeclSyntax.self)?.modifiers ?? Self.modifiers(of: node)
                if modifiers?.contains(where: { $0.detail == nil && shared.contains($0.name.tokenKind) }) == true { return true }
                current = node.parent
            }
            return false
        }

        private static func isExposed(_ member: Syntax, _ modifiers: DeclModifierListSyntax) -> Swift.Bool {
            if isOpen(modifiers) { return true }
            let closed: [TokenKind] = [.keyword(.private), .keyword(.fileprivate), .keyword(.internal), .keyword(.package)]
            guard !modifiers.contains(where: { closed.contains($0.name.tokenKind) }) else { return false }
            var outer = member.parent
            while let node = outer {
                if let found = node.as(ExtensionDeclSyntax.self) { return isOpen(found.modifiers) }
                if name(of: node) != nil { return false }
                outer = node.parent
            }
            return false
        }

        private static func isOpen(_ modifiers: DeclModifierListSyntax) -> Swift.Bool {
            modifiers.contains { $0.detail == nil && [.keyword(.public), .keyword(.open)].contains($0.name.tokenKind) }
        }

        private static func isMember(_ node: Syntax) -> Swift.Bool {
            node.parent?.is(MemberBlockItemSyntax.self) == true || node.parent?.parent?.parent?.is(SourceFileSyntax.self) == true
        }

        private static func modifiers(of node: Syntax) -> DeclModifierListSyntax? {
            node.as(FunctionDeclSyntax.self)?.modifiers ?? node.as(InitializerDeclSyntax.self)?.modifiers
                ?? node.as(SubscriptDeclSyntax.self)?.modifiers ?? node.as(VariableDeclSyntax.self)?.modifiers
                ?? node.as(DeinitializerDeclSyntax.self)?.modifiers
        }

        private static func name(of node: Syntax) -> Swift.String? {
            node.as(ExtensionDeclSyntax.self)?.extendedType.trimmedDescription ?? node.as(StructDeclSyntax.self)?.name.text
                ?? node.as(ClassDeclSyntax.self)?.name.text ?? node.as(EnumDeclSyntax.self)?.name.text
                ?? node.as(ActorDeclSyntax.self)?.name.text ?? node.as(ProtocolDeclSyntax.self)?.name.text
        }
    }
#endif
