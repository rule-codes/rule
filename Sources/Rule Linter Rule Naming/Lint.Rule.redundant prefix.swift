#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `redundant prefix` = Lint.Rule(.`redundant prefix`) { source in
            namingRedundantPrefixNames(in: source.tree).map { Lint.Rule.Site($0) }
        }
    }

    private func namingRedundantPrefixScopeName(_ node: Syntax) -> Swift::String? {
        if let extensionDecl = node.as(ExtensionDeclSyntax.self) {
            let type = extensionDecl.extendedType
            if let identifier = type.as(IdentifierTypeSyntax.self) { return identifier.name.text }
            if let member = type.as(MemberTypeSyntax.self) { return member.name.text }
            return ""
        }
        return namingRedundantPrefixDeclName(node)?.text
    }

    private func namingRedundantPrefixDeclName(_ node: Syntax) -> TokenSyntax? {
        Lint.Scope.Declaration.type(node)?.name
    }

    private func namingRedundantPrefixNames(in tree: SourceFileSyntax) -> [TokenSyntax] {
        var names: [TokenSyntax] = []
        Lint.Syntax.walk(in: tree) { node in
            guard let token = namingRedundantPrefixDeclName(node),
                let enclosing = sequence(first: node, next: \.parent).dropFirst()
                    .lazy.compactMap(namingRedundantPrefixScopeName).first,
                !enclosing.isEmpty
            else { return .visitChildren }
            let declName = token.text
            guard declName.count > enclosing.count, declName.hasPrefix(enclosing) else { return .visitChildren }
            let suffixStart = declName.index(declName.startIndex, offsetBy: enclosing.count)
            if declName[suffixStart].isUppercase { names.append(token) }
            return .visitChildren
        }
        return names
    }
#endif
