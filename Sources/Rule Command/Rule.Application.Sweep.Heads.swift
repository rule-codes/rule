#if Command
    package import Command
    import Console
    import JSON
    import Kernel
    import Process
    import Process_Current
    package import Rule

    extension Rule.Application.Sweep {
        package struct Heads: Sendable, Command::Command.`Protocol` {
            package var into: Swift.String
            package var at: Swift.String
            package var only: Swift.String?
            package var held: Swift.String
            package var output: Swift.Bool = false
            package var forks: Swift.Bool = false
            package var pins: [Swift.String] = []
            package var list: Swift.String = ""

            package init(into: Swift.String = "work/heads.json", at: Swift.String = "", held: Swift.String = "") {
                self.into = into
                self.at = at
                self.held = held
            }
        }
    }

    extension Rule.Application.Sweep.Heads {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "heads",
                abstract: "Write the head of main of every public repository of rule-codes, rule-interfaces and rule-works.",
                discussion: """
                    The file is [{"name", "owner", "sha"}], sorted by name, with no archived repository, no repository \
                    without a head, and no .github repository of an organization other than rule-codes. --at names heads \
                    in place of the pushed ones, as name@commit separated by spaces; with --only, the repositories a \
                    sweep is asked for, a head named by --at while --only is empty is refused. --list names a list of commits by its digest: \
                    the file then holds the commits of lists/<digest>.json on the branch sweeps of GITHUB_REPOSITORY (rule codes sweep list \
                    puts it there) and no head of main, the list goes to list.json beside it, and the results kept for lists \
                    (listed/) to listed-<kind>.jsonl. --forks reads rule-forks too: a sweep \
                    builds the forks, the harness, which pushes what it changes, does not. --held is what a census answers when \
                    asked what it holds; with it, the organizations read are those the answer names under "owners", when \
                    it names any. --output writes started=<now, UTC> to \
                    GITHUB_OUTPUT, and for each --pin name the pushed head of that repository as name=<commit>; \
                    --pin name=commit writes that commit in its place, and an empty commit is the pushed head. The exit status \
                    is 0 when the file is written, 1 when a page of GitHub's answer was lost (fewer repositories were read \
                    than the organizations count), and 2 when GitHub could not be read. It reads GitHub through gh, with \
                    GH_TOKEN.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.into,
                    name: .long(.literal("into")),
                    placeholder: "file",
                    help: .init(abstract: "The file to write (default: work/heads.json).")
                )
                Command::Command.Option(
                    \.at,
                    name: .long(.literal("at")),
                    placeholder: "name@commit ...",
                    help: .init(abstract: "Heads in place of the pushed ones, separated by spaces.")
                )
                Command::Command.Option(
                    \.only,
                    name: .long(.literal("only")),
                    placeholder: "name ...",
                    help: .init(abstract: "The repositories the sweep is asked for, separated by spaces.")
                )
                Command::Command.Option(
                    \.list,
                    name: .long(.literal("list")),
                    placeholder: "digest",
                    help: .init(abstract: "Take the commits of this list in place of the pushed heads.")
                )
                Command::Command.Option(
                    \.held,
                    name: .long(.literal("held")),
                    placeholder: "file",
                    help: .init(abstract: "What a census holds: read the organizations it names, rule-forks among them.")
                )
                Command::Command.Flag(\.forks, name: .long(.literal("forks")), help: .init(abstract: "Read the public repositories of rule-forks too."))
                Command::Command.Flag(\.output, name: .long(.literal("output")), help: .init(abstract: "Write started=<now> and the pinned heads to GITHUB_OUTPUT."))
                Command::Command.Option<Self, Swift.String>.Many(
                    \.pins,
                    name: .long(.literal("pin")),
                    placeholder: "name[=commit]",
                    help: .init(abstract: "With --output, write name=<its pushed head, or the commit given>. Repeat it.")
                )
            }
        }

        package static let organizations: [Swift.String] = ["rule-codes", "rule-interfaces", "rule-works"]

        static func organizations(_ named: [Swift.String], forks: Swift.Bool) -> [Swift.String] {
            forks && !named.contains(Rule.forks) ? named + [Rule.forks] : named
        }

        static func organizations(held: JSON) -> [Swift.String] {
            let owners = (held["owners"].array ?? []).map { Swift.String($0) }.filter { !$0.isEmpty }
            return owners.isEmpty ? organizations : owners
        }

        package static let slack = 5

        package static let query = """
            query($org: String!, $endCursor: String) { organization(login: $org) { \
            repositories(first: 100, after: $endCursor, privacy: PUBLIC, isArchived: false) { \
            pageInfo { hasNextPage endCursor } nodes { name description defaultBranchRef { target { oid } } } } } }
            """

        package static let count = "query($org: String!) { organization(login: $org) { repositories(privacy: PUBLIC, isArchived: false) { totalCount } } }"

        static func entries(lines: [JSON], organization: Swift.String) -> [Entry] {
            lines.compactMap { node in
                let name = Swift.String(node["name"])
                let sha = Swift.String(node["sha"])
                guard !name.isEmpty, !sha.isEmpty else { return nil }
                guard organization == Rule.organization || name != ".github" else { return nil }
                return Entry(name: name, owner: organization, sha: sha, description: Swift.String(node["description"]))
            }
        }

        package static func text(_ entries: [Entry]) -> Swift.String {
            let rows = entries.sorted { ($0.name, $0.owner) < ($1.name, $1.owner) }.map {
                let line = "{\"name\":\"\($0.name)\",\"owner\":\"\($0.owner)\",\"sha\":\"\($0.sha)\""
                return $0.description.isEmpty ? line + "}" : line + ",\"description\":\(Self.quoted($0.description))}"
            }
            return "[" + rows.joined(separator: ",") + "]\n"
        }

        static func quoted(_ text: Swift.String) -> Swift.String {
            var quoted = "\""
            for character in text.unicodeScalars {
                switch character {
                case "\"": quoted += "\\\""
                case "\\": quoted += "\\\\"
                case "\n": quoted += "\\n"
                case "\r": quoted += "\\r"
                case "\t": quoted += "\\t"

                default:
                    if character.value < 0x20 {
                        let digits = Swift.String(character.value, radix: 16)
                        quoted += "\\u" + Swift.String(repeating: "0", count: 4 - digits.count) + digits
                    } else {
                        quoted.unicodeScalars.append(character)
                    }
                }
            }
            return quoted + "\""
        }

        package static func entries(_ entries: [Entry], at: Swift.String) -> [Entry] {
            var asked: [Swift.String: Swift.String] = [:]
            for pair in at.split(separator: " ") {
                guard let sign = pair.firstIndex(of: "@") else { continue }
                asked[pair[..<sign].lowercased()] = Swift.String(pair[pair.index(after: sign)...])
            }
            return entries.map { entry in
                asked[entry.name.lowercased()].map { Entry(name: entry.name, owner: entry.owner, sha: $0, description: entry.description) } ?? entry
            }
        }

        package static func complete(read: Swift.Int, total: Swift.Int) -> Swift.Bool {
            read >= total - slack
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                if let only, only.isEmpty, !at.isEmpty { throw .configuration("--at needs --only: name the same repositories there") }
                var entries: [Rule.Application.Sweep.Heads.Entry] = []
                var total = 0
                var read = 0
                let named = held.isEmpty ? Self.organizations : Self.organizations(held: try Rule.Application.Sweep.read(held))
                let organizations = list.isEmpty ? Self.organizations(named, forks: forks) : []
                if !list.isEmpty { entries = try await listed() }
                for organization in organizations {
                    let nodes = try await Self.gh([
                        "api", "graphql", "--paginate", "-f", "org=\(organization)", "-f", "query=\(Self.query)",
                        "--jq", ".data.organization.repositories.nodes[] | {name, description, sha: (.defaultBranchRef.target.oid // \"\")}",
                    ])
                    let lines = try Self.parse(nodes)
                    read += lines.count
                    entries += Self.entries(lines: lines, organization: organization)
                    let counted = try await Self.gh([
                        "api", "graphql", "-f", "org=\(organization)", "-f", "query=\(Self.count)",
                        "--jq", ".data.organization.repositories.totalCount",
                    ])
                    total += Swift.Int(counted.split(separator: "\n").first.map(Swift.String.init) ?? "") ?? 0
                }
                try Rule.Application.Compose.make(Self.directory(of: into))
                try Rule.Application.Compose.write(Self.text(Self.entries(entries, at: at)), at: into)
                print("\(entries.count) public repositories")
                for pair in at.split(separator: " ") { print(pair.split(separator: "@", maxSplits: 1).joined(separator: " at ")) }
                if output {
                    let started = Rule.Application.Sweep.Claim.text(Swift.Int(Time.Instant.realtime().seconds)) ?? ""
                    let pinned = try Self.pinned(pins, entries: list.isEmpty ? entries : try await tools())
                    for (name, sha) in pinned { print("\(name) at \(sha)") }
                    try Rule.Application.Sweep.output(["started=\(started)"] + pinned.map { "\($0.name)=\($0.sha)" })
                }
                code = Self.complete(read: read, total: total) ? 0 : 1
                if code == 1 { Console.Output.error("read \(read) of \(total) repositories\n") }
            } catch {
                Console.Output.error("rule codes sweep heads: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        package static func pinned(_ pins: [Swift.String], entries: [Entry]) throws(Rule::Rule.Error) -> [(name: Swift.String, sha: Swift.String)] {
            let pushed = Swift.Dictionary(entries.map { ($0.name, $0.sha) }, uniquingKeysWith: { first, _ in first })
            return try pins.map { pin throws(Rule::Rule.Error) in
                let parts = pin.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).map(Swift.String.init)
                let name = parts[0]
                if parts.count == 2, !parts[1].isEmpty { return (name, parts[1]) }
                guard let sha = pushed[name] else {
                    throw .configuration("--pin \(name): no public repository has that name")
                }
                return (name, sha)
            }
        }

        static func directory(of file: Swift.String) -> Swift.String {
            guard let slash = file.lastIndex(of: "/") else { return "." }
            return Swift.String(file[file.startIndex..<slash])
        }

        static func parse(_ text: Swift.String) throws(Rule::Rule.Error) -> [JSON] {
            var lines: [JSON] = []
            for line in text.split(separator: "\n") where !line.isEmpty {
                do throws(JSON.Error) {
                    lines.append(try JSON.parse(Swift.String(line)))
                } catch {
                    throw .configuration("a line of gh's answer is not JSON: \(error)")
                }
            }
            return lines
        }

        static func gh(_ arguments: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.String {
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                let output: Process.Output
                do throws(Process.Error) {
                    output = try Process.Spawn.run(
                        .init(executable: "/usr/bin/env", arguments: ["gh"] + arguments, stdout: .pipe, stderr: .pipe)
                    )
                } catch {
                    throw .process("cannot run gh: \(error)")
                }
                guard case .exited(0) = output.status else {
                    throw .process("gh failed: \(Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self))")
                }
                return Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
            }
        }
    }
#endif
