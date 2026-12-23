#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Naming.Witness {
        internal enum Collector {}
    }

    extension Naming.Witness.Collector {
        internal static func protocols(in tree: SourceFileSyntax) -> [Swift::String: Naming.Witness.Contract] {
            var protocols: [Swift::String: Naming.Witness.Contract] = [:]
            Lint.Syntax.walk(in: tree) { node in
                guard let node = node.as(ProtocolDeclSyntax.self) else { return .visitChildren }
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
                protocols[names.reversed().joined(separator: ".")] = Naming.Witness.Contract(
                    refines: Naming.Witness.paths(node.inheritanceClause),
                    requirements: Swift::Set(requirements)
                )
                return .skipChildren
            }
            return protocols
        }
    }
#endif
