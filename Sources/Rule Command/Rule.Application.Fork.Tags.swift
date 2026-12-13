package import Command
import GitHub
import Process
package import Rule
import Rule_Fork

extension Rule.Application.Fork {
    // UNFROZEN: the command will gain options.
    package struct Tags: Sendable, Command::Command.`Protocol` {
        package var fork: Swift.String
        package var inventory: Swift.String

        package init(fork: Swift.String = "", inventory: Swift.String = "") {
            self.fork = fork
            self.inventory = inventory
        }
    }
}

extension Rule.Application.Fork.Tags {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "tags",
            abstract: "Print each tag of a fork whose commit is in its upstream's history.",
            discussion: """
                The fork is owner/name on GitHub, and rule.codes' inventory states its upstream. The command \
                fetches the fork's tags and the upstream's branches and tags into a scratch bare repository, and \
                prints each tag of the fork whose commit, annotated tags peeled, is reachable from a branch or a \
                tag of the upstream: such a tag ships the upstream's code under that version, where a thin fork \
                has its own history. A last line counts the tags and the findings. The exit status is 0 when no \
                tag is on the upstream's history, 1 otherwise.
                """
        )
    }

    package static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.inventory,
                name: .long(.literal("inventory")),
                placeholder: "path",
                help: .init(abstract: Rule.Inventory.help)
            )
            Command::Command.Positional<Self, Swift.String>(
                \.fork,
                name: "fork",
                placeholder: "fork",
                help: .init(abstract: "The fork: owner/name on GitHub, such as rule-forks/pointfreeco-swift-clocks.")
            )
        }
    }

    package mutating func run() async throws(Rule::Rule.Error) {
        let row = try await Rule.Inventory.obtain(self.inventory)[self.fork]
        guard let row, row.kind == "fork", let upstream = row.upstream else {
            throw .configuration("rule.codes' inventory states no fork \(self.fork) with an upstream")
        }
        let work = try Rule.Application.Fork.work("", tool: "tags", for: row.repository.description)
        Rule.Application.Sweep.remove(work)
        defer { Rule.Application.Sweep.remove(work) }
        let fork = "https://github.com/\(row.repository)"
        let tags = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
            try Rule::Rule.Fork.Tags(fork: fork, upstream: upstream, work: work)
        }
        print(tags.report)
        Process.Exit.normal(tags.findings.isEmpty ? 0 : 1)
    }
}
