#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Naming.Witness {
        internal enum Census {}
    }

    extension Naming.Witness.Census {
        internal static func conformances(in tree: SourceFileSyntax) -> [Swift::String: [Swift::String]] {
            var conformances: [Swift::String: [Swift::String]] = [:]
            Lint.Syntax.walk(in: tree) { node in
                if node.is(ProtocolDeclSyntax.self) { return .skipChildren }
                if let declaration = Lint.Scope.Declaration.implementation(node) {
                    let name = Lint.Scope.Declaration.written(declaration)
                    let paths = Naming.Witness.paths(declaration.inheritanceClause)
                    if !paths.isEmpty {
                        let leaf =
                            Naming.Witness.path(name).split(separator: ".").last.map(Swift::String.init)
                            ?? name
                        conformances[leaf, default: []].append(contentsOf: paths)
                    }
                }
                return .visitChildren
            }
            return conformances
        }
    }
#endif
