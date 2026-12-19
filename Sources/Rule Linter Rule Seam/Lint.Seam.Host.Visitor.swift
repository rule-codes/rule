internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Seam.Host {

    internal final class Visitor: SyntaxVisitor {
        var found: [(node: Syntax, message: Swift::String)] = []

        private func add(_ node: some SyntaxProtocol, _ what: Swift::String, fix: Swift::String) {
            found.append(
                (
                    Syntax(node),
                    "[host boundary] [R6] [L8]: \(what) in a host repository. A host holds assembly only: opening stores, "
                        + "mapping hosts to instances and mounting each product's `Site`. Fix: \(fix)"
                )
            )
        }

        private func isPublic(_ modifiers: DeclModifierListSyntax) -> Swift::Bool {
            modifiers.contains { ["public", "open"].contains($0.name.text) && $0.detail == nil }
        }

        private func check(
            _ node: some SyntaxProtocol,
            name: TokenSyntax,
            modifiers: DeclModifierListSyntax,
            inheritance: InheritanceClauseSyntax?
        ) {
            guard isPublic(modifiers) else { return }
            var words: [Swift::String] = []
            var current = ""
            for character in name.text {
                if character.isUppercase, !current.isEmpty {
                    words.append(current)
                    current = ""
                }
                current.append(character)
            }
            words.append(current)
            let word = words.last ?? name.text
            let inherited = inheritance?.inheritedTypes.map { $0.type.trimmedDescription } ?? []
            guard !Lint.Seam.Host.compositions.contains(word),
                !inherited.contains(where: { Lint.Seam.Host.failures.contains($0) || Lint.Seam.Host.commands.contains($0) })
            else { return }
            add(
                node,
                "the public type `\(name.text)` is not a composition, a command or a failure",
                fix: "move the type, with what it does, into the owning product root or `rule.codes`."
            )
        }

        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name, name: node.name, modifiers: node.modifiers, inheritance: node.inheritanceClause)
            return .visitChildren
        }

        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name, name: node.name, modifiers: node.modifiers, inheritance: node.inheritanceClause)
            return .visitChildren
        }

        override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name, name: node.name, modifiers: node.modifiers, inheritance: node.inheritanceClause)
            return .visitChildren
        }

        override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
            check(node.name, name: node.name, modifiers: node.modifiers, inheritance: node.inheritanceClause)
            return .visitChildren
        }

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            let callee = node.calledExpression.trimmedDescription
            if callee == "Response" || callee.hasSuffix(".Response") || callee == "HTTPResponse",
                node.arguments.contains(where: { $0.label?.text == "body" })
            {
                add(
                    node,
                    "this call builds a response body",
                    fix: "move the response into the owning product's `Site` or `rule.codes`."
                )
            }
            return .visitChildren
        }

        override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
            if Lint.Seam.Host.parsers.contains(node.baseName.text) {
                add(
                    node,
                    "`\(node.baseName.text)` parses a payload",
                    fix: "move the parser into the product that owns the payload."
                )
            }
            return .visitChildren
        }

        override func visit(_ node: StringLiteralExprSyntax) -> SyntaxVisitorContinueKind {
            let text = node.segments.compactMap { $0.as(StringSegmentSyntax.self)?.content.text }.joined()
            let opening = text.drop { $0.isWhitespace }
            if Lint.Seam.Host.statements.contains(where: { opening.hasPrefix($0) }) {
                add(
                    node,
                    "this string is a statement of SQL",
                    fix: "move the statement into the owning product's store, written with typed SQL."
                )
            }
            return .visitChildren
        }
    }
}
