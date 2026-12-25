#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import Git
    import Git_Client
    import JSON
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep {
        @Memberwise
        package struct Push: Sendable, Command::Command.`Protocol` {
            package var work: Swift.String = "work"
            package var heads: Swift.String = ""
            package var site: Swift.String = "https://github.com"
            package var message: Swift.String = ""
            package var name: Swift.String = "Coen ten Thije Boonkkamp"
            package var email: Swift.String = "coen@coenttb.com"
        }
    }

    extension Rule.Application.Sweep.Push {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "push",
                abstract: "Push each change the harness kept to its repository's main, while main stands where the change was proven.",
                discussion: """
                    The work directory holds the harness's results as harness-*.jsonl, its kept changes as \
                    patches/<repository>.patch and, for each repository's organization, heads.json. For each kept change, \
                    main is read at <site>/<owner>/<repository>. When it stands at the head the change was proven on, \
                    that head is fetched, the patch is applied and committed as --name and --email, and the commit \
                    is pushed to main; a push is refused when main moved meanwhile. Otherwise the change is left, and its \
                    line says why. It writes one line for each kept change to <work>/pushed.jsonl. --heads reads the \
                    heads from another file than <work>/heads.json. For each organization the harness writes to, the \
                    variable PUSH_TOKEN_<ORGANIZATION> (RULE_CODES for rule-codes) holds the token that pushes there; \
                    without it a change in that organization is left with the refusal as its reason, and a warning says \
                    so. The exit status is 0 when the lines are written, 2 when the work directory could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The harness's work directory (default: work)."))
                Command::Command.Option(
                    \.heads,
                    name: .long(.literal("heads")),
                    placeholder: "file",
                    help: .init(abstract: "The heads the changes were proven on (default: <work>/heads.json).")
                )
                Command::Command.Option(
                    \.site,
                    name: .long(.literal("site")),
                    placeholder: "address",
                    help: .init(abstract: "Where the repositories are, as <site>/<owner>/<name> (default: https://github.com).")
                )
                Command::Command.Option(\.name, name: .long(.literal("name")), placeholder: "name", help: .init(abstract: "The commit's author (default: Coen ten Thije Boonkkamp)."))
                Command::Command.Option(\.email, name: .long(.literal("email")), placeholder: "address", help: .init(abstract: "The commit author's email address (default: coen@coenttb.com)."))
                Command::Command.Option(\.message, name: .long(.literal("message")), placeholder: "text", help: .init(abstract: "The commit's message (default: names the tool that made the change)."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                try await push()
            } catch {
                Console.Output.error("rule codes sweep push: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        private func push() async throws(Rule::Rule.Error) {
            let work = try Rule.Application.Sweep.Part.absolute(self.work)
            let heads = try Self.heads(file: self.heads.isEmpty ? "\(work)/heads.json" : self.heads)
            await authorize()
            var kept: [JSON] = []
            for entry in try Rule.Application.Sweep.Graph.entries(of: work).sorted() where entry.hasPrefix("harness-") && entry.hasSuffix(".jsonl") {
                kept += try Rule.Application.Sweep.lines("\(work)/\(entry)").filter { Swift.String($0["verdict"]) == "kept" }
            }
            let checkouts = "\(work)/pushed"
            Rule.Application.Sweep.remove(checkouts)
            try Rule.Application.Compose.make(checkouts)
            var lines = ""
            var table: [Swift.String] = []
            for result in kept.sorted(by: { Swift.String($0["name"]) < Swift.String($1["name"]) }) {
                let name = Swift.String(result["name"])
                let proven = Swift.String(result["sha"])
                let tool = Swift.String(result["tool"])
                let owner = heads[name]?.owner ?? Rule.organization
                let text = message.isEmpty ? "Apply the harness's proven change (rule codes sweep harness --tool \(tool))" : message
                let change = Change.patch("\(work)/patches/\(name).patch")
                let outcome = await self.push(name, owner: owner, proven: proven, change: change, message: text, into: checkouts)
                lines += Rule::Rule.Sweep.Harness.Push.line(name: name, owner: owner, proven: proven, tool: tool, commit: outcome.commit, reason: outcome.reason).serialize() + "\n"
                table.append("\(outcome.commit == nil ? "left" : "pushed")\t\(owner)/\(name)\t\(outcome.reason)")
            }
            Rule.Application.Sweep.remove(checkouts)
            try Rule.Application.Compose.write(lines, at: "\(work)/pushed.jsonl")
            print("kept changes: \(kept.count); pushed: \(table.filter { $0.hasPrefix("pushed") }.count)")
            for row in table { print(row) }
        }

        static func heads(file: Swift.String) throws(Rule::Rule.Error) -> [Swift.String: Rule.Application.Sweep.Head] {
            guard File.System.Stat.exists(at: try Rule.Application.Compose.path(file)) else { return [:] }
            return try Rule.Application.Sweep.heads(file)
        }

        static let organizations = ["rule-codes", "rule-interfaces", "rule-works"]

        package static func variable(_ organization: Swift.String) -> Swift.String {
            "PUSH_TOKEN_" + organization.uppercased().replacing("-", with: "_")
        }

        func authorize() async {
            guard site == "https://github.com" else { return }
            for organization in Self.organizations {
                guard let token = Environment.read(Self.variable(organization)), !token.isEmpty else {
                    print("::warning::\(Self.variable(organization)) is not set: no kept change in \(organization) can be pushed")
                    continue
                }
                let base = "\(site)/\(organization)/"
                let authorized = "https://x-access-token:\(token)@github.com/\(organization)/"
                let code: Swift.Int32
                do throws(Rule::Rule.Error) {
                    code = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                        do throws(Process.Error) {
                            let output = try Process.Spawn.run(
                                .init(
                                    executable: "/usr/bin/env",
                                    arguments: ["git", "config", "--global", "url.\(authorized).insteadOf", base],
                                    stdout: .pipe,
                                    stderr: .inherit
                                )
                            )
                            return if case .exited(let value) = output.status { Swift.Int32(value) } else { -1 }
                        } catch {
                            throw .process("cannot run git: \(error)")
                        }
                    }
                } catch {
                    code = -1
                }
                if code != 0 { print("::warning::git could not take the token of \(organization)") }
            }
        }

        func push(
            _ name: Swift.String,
            owner: Swift.String,
            proven: Swift.String,
            change: Change,
            message text: Swift.String,
            into checkouts: Swift.String
        ) async -> Rule::Rule.Sweep.Harness.Push.Outcome {
            let address = "\(site)/\(owner)/\(name)"
            let client = Git.Client()
            let main: Swift.Result<Swift.String, Rule::Rule.Error>
            do throws(Rule::Rule.Error) {
                let ref = try Self.main()
                do throws(Git.Client.Error) {
                    main = .success(try client.probe(address, ref: ref).object.description)
                } catch {
                    main = .failure(.repository("\(error)"))
                }
            } catch {
                main = .failure(error)
            }
            let patched: Swift.Bool
            do { patched = File.System.Stat.exists(at: try Rule.Application.Compose.path(change.file)) } catch { patched = false }
            if case .left(let reason) = Rule::Rule.Sweep.Harness.Push(proven: proven, patched: patched, main: main) {
                if patched, case .success = main { return .moved(reason) }
                return .refused(reason)
            }
            do throws(Rule::Rule.Error) {
                try await Rule.Application.Sweep.fetch(name, at: .init(sha: proven, owner: owner), into: checkouts, site: site)
                let root = try Rule.Application.Compose.path("\(checkouts)/\(name)")
                let file = try Rule.Application.Compose.path(change.file)
                let ref = try Self.main()
                switch change {
                case .patch:
                    do throws(Git.Client.Error) {
                        try client.apply(file, at: root)
                    } catch {
                        return .refused("the patch did not apply: \(Self.first(error))")
                    }

                case .readme:
                    try Rule.Application.Compose.write(try Rule::Rule.Composition.text(at: file), at: "\(checkouts)/\(name)/README.md")
                    do throws(Git.Client.Error) {
                        try client.add(at: root)
                    } catch {
                        return .refused("git could not take the README: \(Self.first(error))")
                    }
                }
                let commit: Git.Object.ID
                do throws(Git.Client.Error) {
                    try client.configure("user.name", self.name, at: root)
                    try client.configure("user.email", email, at: root)
                    commit = try client.commit(message: text, at: root)
                    try client.push(commit, to: address, as: ref, at: root)
                } catch {
                    return .refused("the push was refused: \(Self.first(error))")
                }
                return .pushed(commit)
            } catch {
                return .refused("\(error)")
            }
        }

        static func main() throws(Rule::Rule.Error) -> Git.Ref.Name {
            do throws(Git.Client.Error) {
                return try Rule.Application.Sweep.reference("refs/heads/main")
            } catch {
                throw .repository("\(error)")
            }
        }

        static func first(_ error: Git.Client.Error) -> Swift.String {
            if case .command(_, _, _, let stderr) = error {
                let text = Swift.String(decoding: stderr, as: UTF8.self)
                if let line = text.split(separator: "\n").first(where: { $0.hasPrefix("error:") || $0.hasPrefix("fatal:") || $0.hasPrefix(" ! ") }) {
                    return Swift.String(line)
                }
            }
            return "\(error)"
        }
    }
#endif
