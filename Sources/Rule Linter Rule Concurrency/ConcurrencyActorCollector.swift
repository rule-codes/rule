#if Command
    import Lint
    import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func concurrencyActors(in root: some SyntaxProtocol) -> [Swift::String: Swift::Set<Swift::String>] {
        var actors: [Swift::String: Swift::Set<Swift::String>] = [:]
        for node in Lint.Syntax.collect(ActorDeclSyntax.self, in: root) {
            var names: Swift::Set<Swift::String> = []
            for member in node.memberBlock.members {
                guard let declaration = member.decl.as(VariableDeclSyntax.self),
                    declaration.bindingSpecifier.tokenKind == .keyword(.var),
                    !declaration.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) })
                else { continue }
                for binding in declaration.bindings {
                    guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { continue }
                    if let accessors = binding.accessorBlock?.accessors {
                        guard case .accessors(let list) = accessors,
                            list.allSatisfy({ ["willSet", "didSet"].contains($0.accessorSpecifier.text) })
                        else { continue }
                    }
                    names.insert(name)
                }
            }
            actors[node.name.text] = names
        }
        return actors
    }
#endif
