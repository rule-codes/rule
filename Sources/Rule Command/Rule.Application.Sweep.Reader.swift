#if Command
    package import Command
    import Console
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        package struct Reader: Sendable, Command::Command.`Protocol` {
            package var commit: Swift.String
            package var repository: Swift.String
            package var file: Swift.String
            package var site: Swift.String

            package init(
                commit: Swift.String = "",
                repository: Swift.String = "rule-works/census",
                file: Swift.String = "Sources/Census/Census.Revision.Facts.swift",
                site: Swift.String = "https://rule.codes/hooks/census"
            ) {
                self.commit = commit
                self.repository = repository
                self.file = file
                self.site = site
            }
        }
    }

    extension Rule.Application.Sweep.Reader {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "reader",
                abstract: "Choose the commit of census whose reader the live server accepts.",
                discussion: """
                    The server refuses what a reader of another version read. This writes sha=<commit> to GITHUB_OUTPUT: \
                    --commit when it is given, else the newest of the last 200 commits on main of --repository whose \
                    reader version, in --file, is the one --site states. When none has it, or the site does not answer, \
                    it is the head. The exit status is 0 when a commit is chosen, and 2 when the repository could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.commit, name: .long(.literal("commit")), placeholder: "sha", help: .init(abstract: "The commit to take whatever its reader (default: choose one)."))
                Command::Command.Option(\.repository, name: .long(.literal("repository")), placeholder: "owner/name", help: .init(abstract: "The repository of census (default: rule-works/census)."))
                Command::Command.Option(\.file, name: .long(.literal("file")), placeholder: "path", help: .init(abstract: "The file that states the reader's version."))
                Command::Command.Option(\.site, name: .long(.literal("site")), placeholder: "address", help: .init(abstract: "Where the server states the version it stores, as the member reader."))
            }
        }

        package static func version(in source: Swift.String) -> Swift.Int? {
            for line in source.split(whereSeparator: \.isNewline) {
                guard let found = line.firstRange(of: "let version: Version = ") else { continue }
                return Swift.Int(line[found.upperBound...].prefix(while: \.isNumber))
            }
            return nil
        }

        package static func stored(in answer: Swift.String) -> Swift.Int? {
            do throws(JSON.Error) {
                return Swift.Int(try JSON.parse(answer)["reader"])
            } catch {
                return nil
            }
        }

        package static func chosen(
            of commits: [Swift.String],
            stored: Swift.Int?,
            version: (Swift.String) async throws(Rule::Rule.Error) -> Swift.Int?
        ) async throws(Rule::Rule.Error) -> Swift.String? {
            guard let stored else { return commits.first }
            for commit in commits where try await version(commit) == stored { return commit }
            return commits.first
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                try Rule.Application.Sweep.output(["sha=\(commit.isEmpty ? try await choose() : commit)"])
            } catch {
                Console.Output.error("rule codes sweep reader: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        private func choose() async throws(Rule::Rule.Error) -> Swift.String {
            let clone = Swift.String(try await Self.need(["mktemp", "-d"]).prefix { !$0.isNewline })
            _ = try await Self.need(["git", "clone", "--quiet", "--filter=blob:none", "--no-checkout", "https://github.com/\(repository)", clone])
            let commits = try await Self.need(["git", "-C", clone, "rev-list", "--first-parent", "--max-count=200", "HEAD"])
                .split(whereSeparator: \.isNewline).map(Swift.String.init)
            let answer = try await Rule.Application.Sweep.Lint.run(["curl", "--silent", "--fail", "--max-time", "60", site])
            let chosen = try await Self.chosen(of: commits, stored: answer.code == 0 ? Self.stored(in: answer.out) : nil) { commit throws(Rule::Rule.Error) in
                let shown = try await Rule.Application.Sweep.Lint.run(["git", "-C", clone, "show", "\(commit):\(file)"])
                return shown.code == 0 ? Self.version(in: shown.out) : nil
            }
            _ = try await Rule.Application.Sweep.Lint.run(["rm", "-rf", clone])
            guard let chosen else { throw .repository("\(repository) has no commit") }
            return chosen
        }

        private static func need(_ program: [Swift.String]) async throws(Rule::Rule.Error) -> Swift.String {
            let ended = try await Rule.Application.Sweep.Lint.run(program)
            guard ended.code == 0 else { throw .process("\(program.prefix(3).joined(separator: " ")) ended with \(ended.code): \(ended.err)") }
            return ended.out
        }
    }
#endif
