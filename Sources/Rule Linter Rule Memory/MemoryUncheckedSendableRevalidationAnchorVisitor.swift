internal import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

internal enum MemoryUncheckedSendableRevalidationAnchorVisitor {
}

extension MemoryUncheckedSendableRevalidationAnchorVisitor {

    static func found(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
        var matches: [Lint.Rule.Site] = []
        Lint.Syntax.walk(in: tree) { node in
            if let decl = node.as(StructDeclSyntax.self) {
                matches += check(declaration: decl, inheritanceClause: decl.inheritanceClause)
            } else if let decl = node.as(ClassDeclSyntax.self) {
                matches += check(declaration: decl, inheritanceClause: decl.inheritanceClause)
            } else if let decl = node.as(EnumDeclSyntax.self) {
                matches += check(declaration: decl, inheritanceClause: decl.inheritanceClause)
            } else if let decl = node.as(ActorDeclSyntax.self) {
                matches += check(declaration: decl, inheritanceClause: decl.inheritanceClause)
            } else if let decl = node.as(ExtensionDeclSyntax.self) {
                matches += check(declaration: decl, inheritanceClause: decl.inheritanceClause)
            }
            return .visitChildren
        }
        return matches
    }

    private static func hasUncheckedAttribute(_ inherited: InheritedTypeSyntax) -> Bool {
        if let attributed = inherited.type.as(AttributedTypeSyntax.self) {
            for attribute in attributed.attributes {
                guard let attr = attribute.as(AttributeSyntax.self) else { continue }
                if attr.attributeName.trimmedDescription == "unchecked" {
                    return true
                }
            }
        }
        return false
    }

    private static func isSendableInherited(_ inherited: InheritedTypeSyntax) -> Bool {
        var current = inherited.type
        while let attributed = current.as(AttributedTypeSyntax.self) {
            current = attributed.baseType
        }
        if let identifier = current.as(IdentifierTypeSyntax.self) {
            return identifier.name.text == "Sendable"
        }
        if let member = current.as(MemberTypeSyntax.self) {
            return member.name.text == "Sendable"
        }
        return false
    }

    private static func collectCommentText(_ trivia: Trivia) -> Swift::String {
        var collected: Swift::String = ""
        for piece in trivia {
            switch piece {
            case .lineComment(let text),
                .blockComment(let text),
                .docLineComment(let text),
                .docBlockComment(let text):
                collected.append(text)
                collected.append("\n")

            default:
                continue
            }
        }
        return collected
    }

    private static func hasCompilerLimitationIndicator(_ text: Swift::String) -> Bool {
        let lower = text.lowercased()

        if lower.contains("compiler") {
            let verbs = [
                "cannot", "can't", "cant",
                "doesn't", "doesnt",
                "won't", "wont",
                "limitation",
                "infer",
                "prove",
            ]
            for verb in verbs where lower.contains(verb) {
                return true
            }
        }

        if lower.contains("until swift") { return true }
        if lower.contains("@_rawlayout") { return true }
        if lower.contains("workaround") { return true }

        if lower.contains("category d") {
            return true
        }

        return false
    }

    fileprivate struct AnchorPresence {
        var why: Bool = false
        var whenToRemove: Bool = false
        var tracking: Bool = false
    }

    private static func anchorPresence(_ text: Swift::String) -> AnchorPresence {
        let lower = text.lowercased()
        return AnchorPresence(
            why: lower.contains("why:"),
            whenToRemove: lower.contains("when to remove:"),
            tracking: lower.contains("tracking:")
        )
    }

    private static func site(at inherited: InheritedTypeSyntax, missing: [Swift::String]) -> Lint.Rule.Site {
        Lint.Rule.Site(
            inherited,
            here: missing.isEmpty ? nil : "Missing: " + missing.joined(separator: ", ") + "."
        )
    }

    private static func check(
        declaration: some DeclSyntaxProtocol,
        inheritanceClause: InheritanceClauseSyntax?
    ) -> [Lint.Rule.Site] {
        guard let inheritanceClause else { return [] }

        var triggers: [InheritedTypeSyntax] = []
        for inherited in inheritanceClause.inheritedTypes {
            guard isSendableInherited(inherited) else { continue }
            guard hasUncheckedAttribute(inherited) else { continue }
            triggers.append(inherited)
        }
        guard !triggers.isEmpty else { return [] }

        let trivia = declaration.leadingTrivia
        let commentText = collectCommentText(trivia)

        guard hasCompilerLimitationIndicator(commentText) else { return [] }

        let presence = anchorPresence(commentText)
        guard !presence.isComplete else { return [] }

        return triggers.map { trigger in
            site(at: trigger, missing: presence.missingMarkers)
        }
    }
}

extension MemoryUncheckedSendableRevalidationAnchorVisitor.AnchorPresence {
    var isComplete: Bool { why && whenToRemove && tracking }

    var missingMarkers: [Swift::String] {
        var missing: [Swift::String] = []
        if !why { missing.append("WHY:") }
        if !whenToRemove { missing.append("WHEN TO REMOVE:") }
        if !tracking { missing.append("TRACKING:") }
        return missing
    }
}
