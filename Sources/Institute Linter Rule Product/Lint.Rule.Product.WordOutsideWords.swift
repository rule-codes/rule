public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    /// V1: every word a product's own code shows lives in `<Product> Words`. In a file that imports SwiftUI, outside
    /// `… Words` and test targets, the text given to `Text`, `Label`, `Button`, `.navigationTitle` or `.help` is not a
    /// string literal with words in it. A
    /// literal without letters (a format, a symbol) is allowed; a view takes its words from `<Product> Words`.
    public static let `word outside words` = Lint.Rule(
        id: "word outside words",
        default: .warning,
        controls: [
            .init(
                id: "word outside words text literal",
                source: "import SwiftUI\nstruct Row: View {\n    var body: some View { Text(\"No answers yet\") }\n}",
                path: "Sources/Census SwiftUI/Row.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "word outside words label literal",
                source: "import SwiftUI\nlet label = Label(\"Archive\", systemImage: \"archivebox\")",
                path: "Sources/Census SwiftUI/Toolbar.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "word outside words button and title",
                source: "import SwiftUI\nlet list = List {}.navigationTitle(\"Answers\")\n"
                    + "let archive = Button(\"Archive\") {}",
                path: "Sources/Census SwiftUI/List.swift",
                expectation: .findings(2)
            ),
            .init(
                id: "word outside words qualified text literal",
                source: "import SwiftUI\nlet empty = SwiftUI.Text(\"No answers yet\")",
                path: "Sources/Census SwiftUI/Row.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "word outside words from words",
                source: "import SwiftUI\nstruct Row: View {\n    let words: Words\n"
                    + "    var body: some View { Text(words.empty); Text(\"\\(count) / \\(total)\"); Text(verbatim: \"x\") }\n}",
                path: "Sources/Census SwiftUI/Row.swift",
                expectation: .clean
            ),
            .init(
                id: "word outside words in words",
                source: "import SwiftUI\nlet title = Text(\"No answers yet\")",
                path: "Sources/Census Words/Words.swift",
                expectation: .clean,
                applicability: .inapplicable
            ),
        ],
        observe: { source, severity in
            let swiftUI = source.tree.statements.flatMap { productImports($0.item) }.contains { node in
                node.path.first?.name.text == "SwiftUI"
            }
            return Lint.Rule.productObservation(source, severity: severity, identifier: "word outside words") { place in
                guard !place.test, place.role != "Words", !place.target.hasSuffix("Test Support"), swiftUI else {
                    return nil
                }
                let visitor = ProductWordVisitor(viewMode: .sourceAccurate)
                visitor.walk(source.tree)
                return visitor.literals.map { literal in
                    (
                        literal.position,
                        "[word outside words] [V1]: every word a product's own code shows lives in `<Product> "
                            + "Words`. `\(literal.callee)(\"\(literal.text)\")` in `\(place.target)` shows words of "
                            + "its own; take them from `<Product> Words`."
                    )
                }
            }
        }
    )
}
