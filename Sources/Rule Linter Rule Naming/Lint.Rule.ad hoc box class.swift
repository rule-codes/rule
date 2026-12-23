#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `ad hoc box class` = Lint.Rule(.`ad hoc box class`) { source in
            if source.file.name.id.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            return Lint.Syntax.collect(ClassDeclSyntax.self, in: source.tree, where: namingBoxClassIsFlagged)
                .map { Lint.Rule.Site($0.name) }
        }
    }

    private let namingBoxClassFlaggedNames: Swift::Set<Swift::String> = [
        "Box", "Storage", "Wrap", "Wrapper", "Cell",
    ]

    private func namingBoxClassIsFlaggedName(_ name: Swift::String) -> Swift::Bool {
        var trimmed = name
        if trimmed.hasPrefix("_") {
            trimmed.removeFirst()
        }
        return namingBoxClassFlaggedNames.contains(trimmed)
    }

    private func namingBoxClassIsFlagged(_ node: ClassDeclSyntax) -> Swift::Bool {
        node.inheritanceClause == nil
            && namingBoxClassIsFlaggedName(node.name.text)
            && !namingBoxClassIsCanonicalCoWBacking(node)
    }

    private func namingBoxClassIsCanonicalCoWBacking(_ node: ClassDeclSyntax) -> Swift::Bool {
        var isFinal = false
        for modifier in node.modifiers {
            if modifier.name.tokenKind == .keyword(.final) {
                isFinal = true
                break
            }
        }
        if !isFinal { return false }
        for element in node.attributes {
            if let attribute = element.as(AttributeSyntax.self) {
                let attributeName = attribute.attributeName.trimmedDescription
                if attributeName == "usableFromInline" {
                    return true
                }
            }
        }
        return false
    }
#endif
