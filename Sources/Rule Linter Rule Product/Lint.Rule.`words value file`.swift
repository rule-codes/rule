public import Lint
internal import SwiftSyntax

extension Lint.Rule {
    public static let `words value file` = Lint.Rule(
        id: "words value file",
        default: .warning,
        controls: [
            .init(
                id: "words value file two languages in one file",
                source: "extension Census.Words {\n    public static let english = Census.Words(all: \"All\")\n"
                    + "    public static let dutch: Census.Words = .init(all: \"Alle\")\n}",
                path: "Sources/Census Words/Census.Words.english.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "words value file a language beside the struct",
                source: "extension Census {\n    public struct Words: Sendable {\n        public let all: String\n"
                    + "        public static let english = Self(all: \"All\")\n    }\n}",
                path: "Sources/Census Words/Census.Words.swift",
                expectation: .findings(1)
            ),
            .init(
                id: "words value file one language and its list",
                source: "extension Census.Words {\n    public static let english = Census.Words(all: \"All\")\n"
                    + "    public static let all: [Census.Words] = [english]\n"
                    + "    public static let fallback: Census.Words = .english\n}",
                path: "Sources/Census Words/Census.Words.english.swift",
                expectation: .clean
            ),
        ],
        observe: { source, severity in
            Lint.Rule.productObservation(source, severity: severity, identifier: "words value file") { place in
                guard !place.test else { return nil }
                return WordsValueVisitor.crowded(in: source.tree).map { value in
                    (
                        value.position,
                        "[words value file] [V1]: each language of `\(value.words)` is in a file of its own. "
                            + "`\(value.name)` shares this file with the struct or with another language's texts; "
                            + "move it to `\(value.words).\(value.name).swift`."
                    )
                }
            }
        }
    )
}
