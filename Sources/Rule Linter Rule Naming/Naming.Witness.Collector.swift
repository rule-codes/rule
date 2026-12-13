internal import File_System
internal import Lint
internal import Linter_Rule_Scope
internal import SwiftParser
internal import SwiftSyntax
internal import Synchronization

extension Naming.Witness {
    internal final class Collector: SyntaxVisitor {
        var protocols: [Swift::String: Contract] = [:]

        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            var names = [Naming.Witness.path(node.name.text)]
            var current = node.parent
            while let candidate = current {
                if let ext = candidate.as(ExtensionDeclSyntax.self) {
                    names.append(Naming.Witness.path(ext.extendedType.trimmedDescription))
                } else if let group = candidate.asProtocol((any NamedDeclSyntax).self) {
                    names.append(Naming.Witness.path(group.name.text))
                }
                current = candidate.parent
            }
            let requirements = Naming.Witness.members(node.memberBlock).compactMap(Naming.Witness.key)
            protocols[names.reversed().joined(separator: ".")] = Contract(
                refines: Naming.Witness.paths(node.inheritanceClause),
                requirements: Swift::Set(requirements)
            )
            return .skipChildren
        }
    }
}
