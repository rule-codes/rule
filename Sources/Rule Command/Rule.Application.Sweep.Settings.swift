package import Command
import Console
import GitHub
import GitHub_CLI
import JSON
import Process
package import Rule
import Rule_Composition
import Rule_Sweep

extension Rule.Application.Sweep {
    // UNFROZEN: the command will gain options.
    package struct Settings: Sendable, Command::Command.`Protocol` {
        package var work: Swift.String
        package var slice: Swift.Int
        package var slices: Swift.Int
        package var only: [Swift.String]

        package init(work: Swift.String = "work", slice: Swift.Int = 0, slices: Swift.Int = 1, only: [Swift.String] = []) {
            self.work = work
            self.slice = slice
            self.slices = slices
            self.only = only
        }
    }
}

extension Rule.Application.Sweep.Settings {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "settings",
            abstract: "Read back from GitHub whether main and the tags are protected and private vulnerability reporting and secret scanning are on.",
            discussion: """
                The work directory holds heads.json (rule-codes/Issues#134). For each repository of one slice of \
                it, or of those --only names, it asks GitHub through gh api, with GH_TOKEN, four questions any \
                reader of a public repository may ask: rules/branches/main, rulesets?includes_parents=true, \
                private-vulnerability-reporting and the repository itself. It writes one line for each repository \
                to <work>/settings-1.jsonl, in the shape census record reads as the check settings: green when \
                all four are set, red with what is not, notrun when GitHub did not answer. It sets nothing. With \
                --slices n the sorted names are read in n slices and --slice says which, so that one run asks \
                GitHub few enough questions for the token's hourly limit. The exit status is 0 when the lines are \
                written, 2 when the work directory could not be read.
                """
        )
    }

    package static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
            Command::Command.Option(\.slice, name: .long(.literal("slice")), placeholder: "number", help: .init(abstract: "The slice to read, counted from 0 (default: 0)."))
            Command::Command.Option(\.slices, name: .long(.literal("slices")), placeholder: "count", help: .init(abstract: "How many slices the names are read in (default: 1, every name)."))
            Command::Command.Option<Self, Swift.String>.Many(
                \.only,
                name: .long(.literal("only")),
                placeholder: "repository",
                help: .init(abstract: "Read this repository only, and others named so. Repeat it.")
            )
        }
    }

    package mutating func run() async throws(Rule::Rule.Error) {
        do throws(Rule::Rule.Error) {
            try await read()
        } catch {
            Console.Output.error("rule codes sweep settings: \(error)\n")
            Process.Exit.normal(2)
        }
    }

    private func read() async throws(Rule::Rule.Error) {
        let work = try Rule.Application.Sweep.Part.absolute(self.work)
        let heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
        let names =
            only.isEmpty
            ? Rule::Rule.Sweep.Settings.slice(Swift.Array(heads.keys), number: slice, of: slices)
            : only.filter { heads[$0] != nil }.sorted()
        let github = GitHub.CLI().api
        var lines = ""
        var counts: [Swift.String: Swift.Int] = [:]
        for name in names {
            let sha = heads[name] ?? ""
            let line = await Self.line(name: name, sha: sha, github: github)
            counts[Swift.String(line["state"]), default: 0] += 1
            lines += line.serialize() + "\n"
            print("\(name): settings \(Swift.String(line["state"])) (\(Swift.String(line["detail"])))")
        }
        try Rule.Application.Compose.write(lines, at: "\(work)/settings-1.jsonl")
        print("settings of \(names.count) repositories: \(counts.keys.sorted().map { "\($0) \(counts[$0] ?? 0)" }.joined(separator: ", "))")
    }

    static func line(name: Swift.String, sha: Swift.String, github: GitHub.API) async -> JSON {
        let repository = GitHub.Repository.Slug(owner: .init(Rule.organization), name: .init(name))
        do throws(GitHub.Failure) {
            let settings = Rule::Rule.Sweep.Settings(
                rules: try await github.repositories.rules(repository, branch: "main").items,
                rulesets: try await github.repositories.rulesets(repository, parents: true).items,
                reporting: try await github.repositories.reporting(repository),
                security: try await github.repositories.metadata(repository).security
            )
            return settings.line(name: name, sha: sha)
        } catch {
            return Rule::Rule.Sweep.Reports.notrun(name: name, sha: sha, detail: "GitHub did not answer about \(repository): \(error)")
        }
    }
}
