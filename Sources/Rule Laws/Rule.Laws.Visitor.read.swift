#if Command
    internal import Rule
    import SwiftParser
    import SwiftSyntax

    extension Rule.Laws.Visitor {
        static func read(_ source: Rule.Laws.Source, isSupport: Swift.Bool) -> Rule.Laws.Visitor {
            let tree = Parser.parse(source: source.text)
            let visitor = Rule.Laws.Visitor(file: source.file, isSupport: isSupport, tree: tree)
            visitor.walk(tree)
            return visitor
        }

        var path: [Swift.String] { scopes.flatMap(\.path) }

        func open(
            _ name: TokenSyntax,
            _ parameters: GenericParameterClauseSyntax?,
            _ clause: GenericWhereClauseSyntax?,
            _ attributes: AttributeListSyntax
        ) -> SyntaxVisitorContinueKind {
            let own = path + [Self.plain(name)]
            let answered: [Rule.Laws.Reference] = Self.has("Interface", attributes) ? [.init(path: ["Interface"], scope: own)] : []
            bounds.append((own, Self.references(in: parameters, scope: own) + Self.references(in: clause, scope: own) + answered))
            scopes.append(.init(text: name.text, path: [Self.plain(name)], references: [], isPublic: false, isHidden: Self.isHidden(attributes)))
            return .visitChildren
        }

        func line(of node: Syntax) -> Swift.Int {
            converter.location(for: node.positionAfterSkippingLeadingTrivia).line
        }

        func isShown(_ modifiers: DeclModifierListSyntax) -> Swift.Bool {
            Self.isPublic(modifiers) || modifiers.isEmpty && scopes.last?.isPublic == true
        }

        static func isPublic(_ modifiers: DeclModifierListSyntax) -> Swift.Bool {
            modifiers.contains { $0.name.tokenKind == .keyword(.public) }
        }

        static func isHidden(_ attributes: AttributeListSyntax) -> Swift.Bool { has("_spi", attributes) }

        static func has(_ name: Swift.String, _ attributes: AttributeListSyntax) -> Swift.Bool {
            attributes.contains { $0.as(AttributeSyntax.self).flatMap { path(of: $0.attributeName) }?.last == name }
        }

        static func plain(_ token: TokenSyntax) -> Swift.String { token.text.filter { $0 != "`" } }

        static func path(of type: TypeSyntax) -> [Swift.String]? {
            if let named = type.as(IdentifierTypeSyntax.self) { return [plain(named.name)] }
            guard let member = type.as(MemberTypeSyntax.self), let base = path(of: member.baseType) else { return nil }
            return base + [plain(member.name)]
        }

        static func references(in node: (some SyntaxProtocol)?, scope: [Swift.String]) -> [Rule.Laws.Reference] {
            guard let node else { return [] }
            let types = Types(viewMode: .sourceAccurate)
            types.walk(node)
            return types.paths.map { .init(path: $0, scope: scope) }
        }
    }
#endif
