#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `word outside words`: Self {
            Self(
                "word outside words",
                statement: "every word a product's own code shows lives in `<Product> Words`.",
                reason: nil,
                basis: .judgement("V1"),
                fix: nil,
                applies: .shippedTarget,
                check: .detector(
                    sees: "in a file that imports SwiftUI, a literal with letters given to `Text`, `Label`, `Button`, "
                        + "`.navigationTitle` or `.help`; `Words` targets, Test Support and tests are passed over",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "text literal",
                        at: "Sources/Census SwiftUI/Row.swift",
                        "import SwiftUI\nstruct Row: View {\n    var body: some View { Text(\"No answers yet\") }\n}"
                    ),
                    .breach(
                        "label literal",
                        at: "Sources/Census SwiftUI/Toolbar.swift",
                        "import SwiftUI\nlet label = Label(\"Archive\", systemImage: \"archivebox\")"
                    ),
                    .breach(
                        "button and title",
                        at: "Sources/Census SwiftUI/List.swift",
                        count: 2,
                        "import SwiftUI\nlet list = List {}.navigationTitle(\"Answers\")\n"
                            + "let archive = Button(\"Archive\") {}"
                    ),
                    .breach(
                        "qualified text literal",
                        at: "Sources/Census SwiftUI/Row.swift",
                        "import SwiftUI\nlet empty = SwiftUI.Text(\"No answers yet\")"
                    ),
                    .passes(
                        "from words",
                        at: "Sources/Census SwiftUI/Row.swift",
                        "import SwiftUI\nstruct Row: View {\n    let words: Words\n"
                            + "    var body: some View { Text(words.empty); Text(\"\\(count) / \\(total)\"); Text(verbatim: \"x\") }\n}"
                    ),
                    .outside(
                        "in words",
                        at: "Sources/Census Words/Words.swift",
                        "import SwiftUI\nlet title = Text(\"No answers yet\")"
                    ),
                ]
            )
        }
    }
#endif
