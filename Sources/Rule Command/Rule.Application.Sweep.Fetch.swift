public import Command
import Console
import Process
public import Rule_Model

extension Rule.Application.Sweep {
    /// `rule codes sweep fetch`: repositories of the organization at the sweep's heads, one commit deep.
    public struct Fetch: Sendable, Command::Command.`Protocol` {
        public var names: [Swift.String]
        public var heads: Swift.String
        public var into: Swift.String

        public init(names: [Swift.String] = [], heads: Swift.String = "work/heads.json", into: Swift.String = "fleet") {
            self.names = names
            self.heads = heads
            self.into = into
        }
    }
}

extension Rule.Application.Sweep.Fetch {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "fetch",
            abstract: "Fetch repositories of the organization at the sweep's heads, one commit deep.",
            discussion: """
                Each repository named, or every repository --heads names when none is, is fetched at the commit \
                --heads gives it into <into>/<name>, one commit deep, with a branch main at that commit; 16 at a \
                time, each in four attempts. A checkout already there is kept. The exit status is 0 when every \
                repository was fetched, 1 when one was not (each is named on standard error), 2 when the heads \
                could not be read.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.heads,
                name: .long(.literal("heads")),
                placeholder: "file",
                help: .init(abstract: "The sweep's heads, [{\"name\", \"sha\"}] (default: work/heads.json).")
            )
            Command::Command.Option(
                \.into,
                name: .long(.literal("into")),
                placeholder: "directory",
                help: .init(abstract: "The directory the checkouts go into (default: fleet).")
            )
            Command::Command.Positional<Self, Swift.String>.Many(
                \.names,
                name: "names",
                placeholder: "repository",
                arity: .atLeast(0),
                help: .init(abstract: "A repository to fetch; none is every repository of the heads.")
            )
        }
    }

    public mutating func run() async throws(Rule_Model::Rule.Error) {
        let code: Swift.Int32
        do throws(Rule_Model::Rule.Error) {
            let heads = try Rule.Application.Sweep.heads(self.heads)
            try Rule.Application.Compose.make(into)
            let names = names.isEmpty ? heads.keys.sorted() : names
            let failed = await Rule.Application.Sweep.fetch(names, heads: heads, into: into)
            for failure in failed { Console.Output.error("\(failure.name): \(failure.error)\n") }
            print("fetched \(names.count - failed.count) of \(names.count) repositories")
            code = failed.isEmpty ? 0 : 1
        } catch {
            Console.Output.error("rule codes sweep fetch: \(error)\n")
            code = 2
        }
        Process.Exit.normal(code)
    }
}
