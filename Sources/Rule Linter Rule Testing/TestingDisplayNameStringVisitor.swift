#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `test display name string` = Lint.Rule(
            .`test display name string`,
            repair: { source in
                guard let contents = testingDisplayNameStringFixed(source) else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: contents)])
            }
        ) { source in
            TestingDisplayNameStringVisitor.matches(in: source.tree)
        }
    }

    private let displayNameOperatorCharacters: Set<Character> = [
        "/", "=", "-", "+", "!", "*", "%", "<", ">", "&", "|", "^", "~", ".", "?",
    ]

    internal func testingDisplayNameAttribute(_ attributes: AttributeListSyntax) -> AttributeSyntax? {
        for attribute in attributes {
            guard let attr = attribute.as(AttributeSyntax.self) else { continue }
            let name = attr.attributeName.trimmedDescription
            for candidate in ["Test", "Suite"]
            where name == candidate || name.hasSuffix(".\(candidate)") {
                return attr
            }
        }
        return nil
    }

    internal func testingDisplayNameLiteral(_ attribute: AttributeSyntax) -> StringLiteralExprSyntax? {
        guard case .argumentList(let arguments) = attribute.arguments else { return nil }
        for argument in arguments {
            guard argument.label == nil else { continue }
            if let literal = argument.expression.as(StringLiteralExprSyntax.self) { return literal }
        }
        return nil
    }

    internal func testingDisplayNameContent(_ literal: StringLiteralExprSyntax) -> Swift::String? {
        var content = ""
        for segment in literal.segments {
            guard case .stringSegment(let plain) = segment else { return nil }
            content += plain.content.text
        }
        return content
    }

    internal func testingDisplayNameDuplicatesDeclaration(
        name: TokenSyntax,
        content: Swift::String
    ) -> Swift::Bool {
        let spelled = name.trimmedDescription
        return spelled.hasPrefix("`") && spelled.hasSuffix("`")
            && Swift::String(spelled.dropFirst().dropLast()) == content
    }

    internal func displayNameCanBeRawIdentifier(_ text: Swift::String) -> Swift::Bool {
        guard !text.isEmpty else { return false }
        for character in text {
            if character == "`" || character == "\\" { return false }
            if character.isWhitespace && character != " " { return false }
        }
        guard text.contains(where: { $0 != " " }) else { return false }
        guard text.contains(where: { !displayNameOperatorCharacters.contains($0) }) else {
            return false
        }
        return true
    }

    internal enum TestingDisplayNameStringVisitor {}

    extension TestingDisplayNameStringVisitor {

        static func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(Syntax.self, in: tree).compactMap { node in
                if let function = node.as(FunctionDeclSyntax.self) {
                    return check(name: function.name, attributes: function.attributes)
                }
                return Lint.Scope.Declaration.nominal(node).flatMap { check(name: $0.name, attributes: $0.attributes) }
            }
        }

        private static func check(name: TokenSyntax, attributes: AttributeListSyntax) -> Lint.Rule.Site? {
            guard let attribute = testingDisplayNameAttribute(attributes) else { return nil }
            guard let literal = testingDisplayNameLiteral(attribute) else { return nil }
            guard let content = testingDisplayNameContent(literal) else { return nil }
            guard displayNameCanBeRawIdentifier(content) else { return nil }

            let isDuplicate = testingDisplayNameDuplicatesDeclaration(name: name, content: content)
            return Lint.Rule.Site(literal, case: isDuplicate ? "duplicate" : "display name")
        }
    }
#endif
