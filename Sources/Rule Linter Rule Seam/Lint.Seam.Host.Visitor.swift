internal import Lint
internal import Lint_Rule_Scope
internal import SwiftSyntax

extension Lint.Seam.Host {

    internal struct Visitor {
        var found: [(node: Syntax, name: Swift::String, values: [Swift::String: Swift::String])] = []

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

        private mutating func add(
            _ node: some SyntaxProtocol,
            case name: Swift::String,
            _ values: [Swift::String: Swift::String] = [:]
        ) {
            found.append((Syntax(node), name, values))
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
            add(name, case: "public type", ["name": name.text])
        }

        private mutating func visit(_ node: FunctionCallExprSyntax) {
            let callee = node.calledExpression.trimmedDescription
            if callee == "Response" || callee.hasSuffix(".Response") || callee == "HTTPResponse",
                node.arguments.contains(where: { $0.label?.text == "body" })
            {
                add(node, case: "response body")
            }
        }

        private mutating func visit(_ node: DeclReferenceExprSyntax) {
            if Lint.Seam.Host.parsers.contains(node.baseName.text) {
                add(node, case: "payload parser", ["name": node.baseName.text])
            }
        }

        private mutating func visit(_ node: StringLiteralExprSyntax) {
            let text = node.segments.compactMap { $0.as(StringSegmentSyntax.self)?.content.text }.joined()
            let opening = text.drop { $0.isWhitespace }
            if Lint.Seam.Host.statements.contains(where: { opening.hasPrefix($0) }) {
                add(node, case: "statement of SQL")
            }
        }
    }
}
