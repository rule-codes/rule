public import Command
import Console
import JSON
import Process
public import Rule
import Rule_Composition
import Rule_GitHub
import Rule_Sweep

extension Rule.Application.Sweep {
    // UNFROZEN: the command will gain options.
    public struct Settings: Sendable, Command::Command.`Protocol` {
        public var work: Swift.String
        public var slice: Swift.Int
        public var slices: Swift.Int
        public var only: [Swift.String]

        public init(work: Swift.String = "work", slice: Swift.Int = 0, slices: Swift.Int = 1, only: [Swift.String] = []) {
            self.work = work
            self.slice = slice
            self.slices = slices
            self.only = only
        }
    }
}

extension Rule.Application.Sweep.Settings {
    public static var configuration: Command::Command.Configuration {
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

    public static var schema: Command::Command.Schema.Definition<Self> {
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

    public mutating func run() async throws(Rule::Rule.Error) {
        do throws(Rule::Rule.Error) {
            try read()
        } catch {
            Console.Output.error("rule codes sweep settings: \(error)\n")
            Process.Exit.normal(2)
        }
    }

    private func read() throws(Rule::Rule.Error) {
        let work = try Rule.Application.Sweep.Part.absolute(self.work)
        let heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
        let names =
            only.isEmpty
            ? Rule::Rule.Sweep.Settings.slice(Swift.Array(heads.keys), number: slice, of: slices)
            : only.filter { heads[$0] != nil }.sorted()
        var lines = ""
        var counts: [Swift.String: Swift.Int] = [:]
        for name in names {
            let sha = heads[name] ?? ""
            let line = Self.line(name: name, sha: sha)
            counts[Swift.String(line["state"]), default: 0] += 1
            lines += line.serialize() + "\n"
            print("\(name): settings \(Swift.String(line["state"])) (\(Swift.String(line["detail"])))")
        }
        try Rule.Application.Compose.write(lines, at: "\(work)/settings-1.jsonl")
        print("settings of \(names.count) repositories: \(counts.keys.sorted().map { "\($0) \(counts[$0] ?? 0)" }.joined(separator: ", "))")
    }

    static func line(name: Swift.String, sha: Swift.String) -> JSON {
        let base = "repos/\(Rule.organization)/\(name)"
        var answers: [JSON] = []
        for path in ["\(base)/rules/branches/main", "\(base)/rulesets?includes_parents=true", "\(base)/private-vulnerability-reporting", base] {
            switch Self.answer(path) {
            case .success(let json):
                answers.append(json)

            case .failure(let failure):
                return Rule::Rule.Sweep.Reports.notrun(name: name, sha: sha, detail: failure.reason)
            }
        }
        guard let settings = Rule::Rule.Sweep.Settings(rules: answers[0], rulesets: answers[1], reporting: answers[2], repository: answers[3]) else {
            return Rule::Rule.Sweep.Reports.notrun(name: name, sha: sha, detail: "GitHub's answers are not the shape it documents")
        }
        return settings.line(name: name, sha: sha)
    }

    static func answer(_ path: Swift.String) -> Swift.Result<JSON, Unanswered> {
        let response: Rule.GitHub.Transport.Response
        do throws(Rule.GitHub.Transport.Error) {
            response = try Rule.GitHub.Transport.request(method: "GET", path: path)
        } catch {
            return .failure(.init(reason: "GET \(path): \(error)"))
        }
        guard (200..<300).contains(response.status) else { return .failure(.init(reason: "GET \(path) answered \(response.status)")) }
        do throws(JSON.Error) {
            return .success(try JSON.parse(response.body))
        } catch {
            return .failure(.init(reason: "GET \(path) is not JSON: \(error)"))
        }
    }
}
