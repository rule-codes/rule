#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `hoisted name underscore` = Lint.Rule(
            .`hoisted name underscore`
        ) { source in
            hoistedNames(in: source.tree).map { name in
                let text = name.text
                let joined = "__" + text.dropFirst(2).split(separator: "_").joined()
                return Lint.Rule.Site(name, case: "underscore", ["name": text, "joined": joined])
            }
        }
    }

    private func hoistedNames(in tree: SourceFileSyntax) -> [TokenSyntax] {
        var names: [TokenSyntax] = []
        Lint.Syntax.walk(in: tree) { node in
            let name = Lint.Scope.Declaration.type(node)?.name ?? node.as(TypeAliasDeclSyntax.self)?.name
            if let name, name.text.hasPrefix("__"), name.text.dropFirst(2).contains("_") {
                names.append(name)
            }
            return .visitChildren
        }
        return names
    }
#endif
