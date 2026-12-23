#if Command
    internal import Rule
    internal import SwiftSyntax

    extension Rule.Source.Surface {
        struct Conformances {
            var inherits: [Swift.String: Swift.Set<Swift.String>] = [:]
        }
    }

    extension Rule.Source.Surface.Conformances {
        mutating func read(_ node: Syntax) {
            if let group = node.asProtocol((any DeclGroupSyntax).self), let name = Self.name(of: node) {
                let inherited = group.inheritanceClause?.inheritedTypes.compactMap { Self.path(of: $0.type) } ?? []
                if !inherited.isEmpty {
                    let owner = [Self.owner(of: node), name].compactMap { $0 }.joined(separator: ".")
                    inherits[owner, default: []].formUnion(inherited)
                }
            }
            for child in node.children(viewMode: .sourceAccurate) { read(child) }
        }

        func protocols(of type: Swift.String) -> Swift.Set<Swift.String> {
            var seen: Swift.Set<Swift.String> = []
            var waiting = [type]
            while let next = waiting.popLast() {
                for inherited in inherits[next] ?? [] where seen.insert(inherited).inserted { waiting.append(inherited) }
            }
            return Swift.Set(seen.compactMap { $0.split(separator: ".").last.map { Swift.String($0) } })
        }

        static func owner(of node: Syntax) -> Swift.String? {
            let names = sequence(first: node, next: \.parent).dropFirst().compactMap { Self.name(of: $0) }
            return names.isEmpty ? nil : names.reversed().joined(separator: ".")
        }

        private static func name(of node: Syntax) -> Swift.String? {
            if let extended = node.as(ExtensionDeclSyntax.self) { return path(of: extended.extendedType) }
            guard node.asProtocol((any DeclGroupSyntax).self) != nil else { return nil }
            return node.asProtocol((any NamedDeclSyntax).self)?.name.text
        }

        private static func path(of type: TypeSyntax) -> Swift.String? {
            if let attributed = type.as(AttributedTypeSyntax.self) { return path(of: attributed.baseType) }
            if let identifier = type.as(IdentifierTypeSyntax.self) { return identifier.name.text }
            guard let member = type.as(MemberTypeSyntax.self), let base = path(of: member.baseType) else { return nil }
            return "\(base).\(member.name.text)"
        }
    }
#endif
