public import Command
import Lint
public import Rule
import Rule_Linter_Rule_Naming

extension Rule.Application {
    public struct Words: Sendable, Command::Command.`Protocol` {
        public init() {}
    }
}

extension Rule.Application.Words {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "words",
            abstract: "Print the fleet's fixed words and the names each one replaces.",
            discussion: """
                Each line is one meaning, the word the fleet uses for it, and the names the lint rule fleet word \
                finds in its place. The table is the data that rule reads.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {}
    }

    public mutating func run() async throws(Rule::Rule.Error) {
        for line in Self.lines() { print(line) }
    }

    public static func lines() -> [Swift.String] {
        Lint.Word.fleet.map { word in
            let replaced = word.members + word.labels.map { "\($0):" } + word.cases.map { ".\($0)" } + word.types
            return "\(word.meaning): \(word.word)" + (replaced.isEmpty ? "" : "; replaces \(replaced.joined(separator: ", "))")
        }
    }
}
