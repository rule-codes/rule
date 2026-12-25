#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `exported import` = Lint.Rule(.`exported import`) { source in
            let path = source.file.name.id
            guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                return []
            }
            let exportsFile = architectureExportedImportIsTargetExportsFile(source.address)
            return Lint.Syntax.collect(ImportDeclSyntax.self, in: source.tree).flatMap { node -> [Lint.Rule.Site] in
                if exportsFile, node.importKindSpecifier == nil,
                    node.modifiers.contains(where: { $0.name.tokenKind == .keyword(.public) })
                {
                    return []
                }
                return node.attributes.compactMap { element -> Lint.Rule.Site? in
                    guard let attribute = element.as(AttributeSyntax.self),
                        attribute.attributeName.trimmedDescription == "_exported"
                    else { return nil }
                    return Lint.Rule.Site(attribute)
                }
            }
        }
    }

    internal func architectureExportedImportIsTargetExportsFile(_ file: Path::Path) -> Swift::Bool {
        let path = file.portable
        let components = path.split(separator: "/", omittingEmptySubsequences: true)
        return components.last == "exports.swift"
            && components.dropLast(2).last == "Sources"
    }
#endif
