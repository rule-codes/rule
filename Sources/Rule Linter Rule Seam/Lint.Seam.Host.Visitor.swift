internal import Lint
internal import Linter_Rule_Scope
internal import SwiftSyntax

extension Lint.Seam.Host {

    internal struct Visitor {
        var found: [(node: Syntax, message: Swift::String)] = []

        init(in tree: some SyntaxProtocol) {
            for node in Lint.Syntax.collect(Syntax.self, in: tree) {
                if let declaration = node.as(StructDeclSyntax.self) {
                    check(declaration.name, modifiers: declaration.modifiers, inheritance: declaration.inheritanceClause)
                } else if let declaration = node.as(ClassDeclSyntax.self) {
                    check(declaration.name, modifiers: declaration.modifiers, inheritance: declaration.inheritanceClause)
                } else if let declaration = node.as(EnumDeclSyntax.self) {
                    check(declaration.name, modifiers: declaration.modifiers, inheritance: declaration.inheritanceClause)
                } else if let declaration = node.as(ActorDeclSyntax.self) {
                    check(declaration.name, modifiers: declaration.modifiers, inheritance: declaration.inheritanceClause)
                } else if let call = node.as(FunctionCallExprSyntax.self) {
                    visit(call)
                } else if let reference = node.as(DeclReferenceExprSyntax.self) {
                    visit(reference)
                } else if let literal = node.as(StringLiteralExprSyntax.self) {
                    visit(literal)
                }
            }
        }

        private mutating func add(_ node: some SyntaxProtocol, _ what: Swift::String, fix: Swift::String) {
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

        private mutating func check(
            _ name: TokenSyntax,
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
                name,
                "the public type `\(name.text)` is not a composition, a command or a failure",
                fix: "move the type, with what it does, into the owning product root or `rule.codes`."
            )
        }

        private mutating func visit(_ node: FunctionCallExprSyntax) {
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
        }

        private mutating func visit(_ node: DeclReferenceExprSyntax) {
            if Lint.Seam.Host.parsers.contains(node.baseName.text) {
                add(
                    node,
                    "`\(node.baseName.text)` parses a payload",
                    fix: "move the parser into the product that owns the payload."
                )
            }
        }

        private mutating func visit(_ node: StringLiteralExprSyntax) {
            let text = node.segments.compactMap { $0.as(StringSegmentSyntax.self)?.content.text }.joined()
            let opening = text.drop { $0.isWhitespace }
            if Lint.Seam.Host.statements.contains(where: { opening.hasPrefix($0) }) {
                add(
                    node,
                    "this string is a statement of SQL",
                    fix: "move the statement into the owning product's store, written with typed SQL."
                )
            }
        }
    }
}
