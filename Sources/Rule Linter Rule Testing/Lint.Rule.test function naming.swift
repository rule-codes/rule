#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `test function naming` = Lint.Rule(
            .`test function naming`,
            repair: { source in
                let rewriter = TestingFunctionNamingRewriter(taken: testingFunctionNames(in: source.tree))
                let rewritten = rewriter.visit(source.tree)
                guard rewriter.changed else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: rewritten.description)])
            }
        ) { source in
            Lint.Syntax.collect(
                FunctionDeclSyntax.self,
                in: source.tree,
                where: { functionNamingHasTestAttribute($0.attributes) && testingFunctionNamingReported($0) }
            )
            .map { Lint.Rule.Site($0.name) }
        }
    }

    internal func testingFunctionSentence(_ name: Swift::String) -> Swift::String? {
        var text = Swift::Substring(name)
        if text.hasPrefix("test"), let next = text.dropFirst(4).first, next.isUppercase || next == "_" {
            text = text.dropFirst(4)
        }
        var words: [Swift::String] = []
        var word = ""
        let characters = Swift::Array(text)
        for (offset, character) in characters.enumerated() {
            if character == "_" {
                if !word.isEmpty { words.append(word) }
                word = ""
                continue
            }
            if character.isUppercase, let last = word.last {
                let nextIsLower = offset + 1 < characters.count && characters[offset + 1].isLowercase
                if !last.isUppercase || nextIsLower {
                    words.append(word)
                    word = ""
                }
            }
            word.append(character)
        }
        if !word.isEmpty { words.append(word) }
        let sentence = words.map { word in
            word.count > 1 && word.allSatisfy({ $0.isUppercase || $0.isNumber }) ? word : word.lowercased()
        }
        return sentence.isEmpty ? nil : sentence.joined(separator: " ")
    }

    internal func testingFunctionNames(in tree: SourceFileSyntax) -> Swift::Set<Swift::String> {
        Swift::Set(
            Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree).map {
                Lint.Syntax.Identifier.unescaped($0.name.text)
            }
        )
    }

    internal final class TestingFunctionNamingRewriter: SyntaxRewriter {
        var taken: Swift::Set<Swift::String>
        var changed: Swift::Bool = false

        init(taken: Swift::Set<Swift::String>) {
            self.taken = taken
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: FunctionDeclSyntax) -> DeclSyntax {
            let visited = super.visit(node)
            guard let function = visited.as(FunctionDeclSyntax.self),
                functionNamingHasTestAttribute(function.attributes),
                testingFunctionNamingReported(function),
                let sentence = testingFunctionSentence(function.name.text),
                !taken.contains(sentence)
            else { return visited }
            taken.insert(sentence)
            changed = true
            return DeclSyntax(
                function.with(
                    \.name,
                    .identifier("`\(sentence)`", leadingTrivia: function.name.leadingTrivia, trailingTrivia: function.name.trailingTrivia)
                )
            )
        }
    }

    internal func testingFunctionNamingReported(_ node: FunctionDeclSyntax) -> Swift::Bool {
        !node.name.trimmedDescription.hasPrefix("`") && node.name.text.dropFirst().contains(where: { $0.isUppercase })
    }

    internal func functionNamingHasTestAttribute(_ attributes: AttributeListSyntax) -> Swift::Bool {
        testingHasAttribute(attributes, named: "Test")
    }
#endif
