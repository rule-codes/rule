#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `state split across await` = Lint.Rule(.`state split across await`, suppression: .next) { source in
            ConcurrencyStateSplit.positions(in: source.tree).sorted().map { Lint.Rule.Site(at: $0) }
        }
    }

    internal enum ConcurrencyStateSplit {
    }

    extension ConcurrencyStateSplit {
        static func positions(in tree: SourceFileSyntax) -> Swift::Set<AbsolutePosition> {
            let actors = concurrencyActors(in: tree)
            var positions: Swift::Set<AbsolutePosition> = []
            for node in Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree) {
                guard let body = node.body else { continue }
                let parameters = node.signature.parameterClause.parameters
                let names = Swift::Set(parameters.map { ($0.secondName ?? $0.firstName).text })
                if let isolated = parameters.first(where: isIsolated) {
                    let walker = ConcurrencyStateSplitWalker(properties: [], isolated: (isolated.secondName ?? isolated.firstName).text)
                    walker.walk(body)
                    positions.formUnion(walker.positions)
                    continue
                }
                let isStatic = node.modifiers.contains {
                    [.keyword(.static), .keyword(.class), .keyword(.nonisolated)].contains($0.name.tokenKind)
                }
                guard !isStatic, let owner = owner(of: Syntax(node)), let properties = actors[owner] else { continue }
                let walker = ConcurrencyStateSplitWalker(properties: properties.subtracting(names), isolated: nil)
                walker.walk(body)
                positions.formUnion(walker.positions)
            }
            return positions
        }

        private static func isIsolated(_ parameter: FunctionParameterSyntax) -> Swift::Bool {
            guard let attributed = parameter.type.as(AttributedTypeSyntax.self) else { return false }
            return attributed.specifiers.contains { $0.trimmedDescription == "isolated" }
        }

        private static func owner(of node: Syntax) -> Swift::String? {
            guard let block = node.parent?.parent?.parent?.as(MemberBlockSyntax.self) else { return nil }
            if let actor = block.parent?.as(ActorDeclSyntax.self) { return actor.name.text }
            if let extensionDecl = block.parent?.as(ExtensionDeclSyntax.self) { return concurrencyLeafName(extensionDecl.extendedType) }
            return nil
        }
    }
#endif
