#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `type name capital` = Lint.Rule(
            .`type name capital`
        ) { source in
            let path = source.file.name.id
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else { return [] }
            return namingTypeNameCapitalSites(in: source.tree)
        }
    }

    internal func namingTypeNameStartsCapital(_ text: Swift::String) -> Swift::Bool {
        let name = text.filter { $0 != "`" }
        guard let first = name.first(where: { $0 != "_" }) else { return true }
        return first.isUppercase || first.isNumber
    }

    private func namingTypeNameCapitalSites(in tree: SourceFileSyntax) -> [Lint.Rule.Site] {
        var sites: [Lint.Rule.Site] = []
        Lint.Syntax.walk(in: tree) { node in
            let name = Lint.Scope.Declaration.type(node)?.name
            if let name, !namingTypeNameStartsCapital(name.text) {
                sites.append(Lint.Rule.Site(name, case: "lowercase", ["name": name.text.filter { $0 != "`" }]))
            }
            return .visitChildren
        }
        return sites
    }
#endif
