import Lint
internal import SwiftSyntax

/// The stored instance `var`s of each actor of a file.
internal final class ConcurrencyActorCollector: SyntaxVisitor {
    var actors: [Swift::String: Swift::Set<Swift::String>] = [:]

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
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
        return .visitChildren
    }
}
