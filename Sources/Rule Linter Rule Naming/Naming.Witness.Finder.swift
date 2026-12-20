internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Naming.Witness {
    internal enum Finder {}
}

extension Naming.Witness.Finder {
    internal static func spans(
        in tree: SourceFileSyntax,
        conformances: [Swift::String: [Swift::String]],
        known: [Swift::String: Naming.Witness.Contract]
    ) -> [Range<AbsolutePosition>] {
        var spans: [Range<AbsolutePosition>] = []
        var cache: [Swift::String: Swift::Set<Swift::String>] = [:]
        func requirements(of name: Swift::String) -> Swift::Set<Swift::String> {
            let leaf = Naming.Witness.path(name).split(separator: ".").last.map(Swift::String.init) ?? name
            if let hit = cache[leaf] { return hit }
            let found = Naming.Witness.requirements(of: conformances[leaf] ?? [], in: known)
            cache[leaf] = found
            return found
        }
        Lint.Syntax.walk(in: tree) { node in
            if node.is(ProtocolDeclSyntax.self) { return .skipChildren }
            guard let found = owner(node) else { return .visitChildren }
            let wanted = requirements(of: found.name)
            guard !wanted.isEmpty else { return .visitChildren }
            for member in Naming.Witness.members(found.block) {
                guard let key = Naming.Witness.key(member), wanted.contains(key) else { continue }
                spans.append(member.positionAfterSkippingLeadingTrivia..<head(member))
            }
            return .visitChildren
        }
        return spans
    }

    private static func owner(_ node: Syntax) -> (name: Swift::String, block: MemberBlockSyntax)? {
        if let node = node.as(StructDeclSyntax.self) { return (node.name.text, node.memberBlock) }
        if let node = node.as(EnumDeclSyntax.self) { return (node.name.text, node.memberBlock) }
        if let node = node.as(ClassDeclSyntax.self) { return (node.name.text, node.memberBlock) }
        if let node = node.as(ActorDeclSyntax.self) { return (node.name.text, node.memberBlock) }
        if let node = node.as(ExtensionDeclSyntax.self) {
            return (node.extendedType.trimmedDescription, node.memberBlock)
        }
        return nil
    }

    static func head(_ decl: DeclSyntax) -> AbsolutePosition {
        if let function = decl.as(FunctionDeclSyntax.self), let body = function.body { return body.position }
        if let initializer = decl.as(InitializerDeclSyntax.self), let body = initializer.body { return body.position }
        if let subscriptDecl = decl.as(SubscriptDeclSyntax.self), let accessors = subscriptDecl.accessorBlock {
            return accessors.position
        }
        if let variable = decl.as(VariableDeclSyntax.self), let accessors = variable.bindings.first?.accessorBlock {
            return accessors.position
        }
        if let group = decl.asProtocol((any DeclGroupSyntax).self) { return group.memberBlock.position }
        return decl.endPositionBeforeTrailingTrivia
    }
}
