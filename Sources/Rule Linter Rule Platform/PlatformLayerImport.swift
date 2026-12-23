#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum PlatformLayerImport {}

    extension PlatformLayerImport {
        internal static func found(in tree: SourceFileSyntax, exempt: Swift::Set<Swift::String>) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
            var reportedModules: Swift::Set<Swift::String> = []
            Lint.Syntax.walk(in: tree) { node in
                guard let node = node.as(ImportDeclSyntax.self) else { return .visitChildren }
                let pathText = node.path.trimmedDescription
                let firstComponent = pathText.split(separator: ".").first.map(Swift::String.init) ?? pathText
                guard platformLayerImportForbiddenModules[firstComponent] != nil,
                    !exempt.contains(firstComponent),
                    !reportedModules.contains(firstComponent)
                else {
                    return .visitChildren
                }
                reportedModules.insert(firstComponent)
                matches.append(Lint.Rule.Site(node.path))
                return .visitChildren
            }
            return matches
        }
    }
#endif
