#if Command
    package import Command
    import Console
    import Environment
    import Process
    import Process_Current
    package import Rule

    extension Rule.Application.Sweep {
        package struct Last: Sendable, Command::Command.`Protocol` {
            package var platform: Swift.String
            package var repository: Swift.String
            package var into: Swift.String

            package init(platform: Swift.String = "", repository: Swift.String = "", into: Swift.String = "work/last.json") {
                self.platform = platform
                self.repository = repository
                self.into = into
            }
        }
    }

    extension Rule.Application.Sweep.Last {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "last",
                abstract: "Write the state of a platform's last sweep, state/<platform>.json of the branch sweeps.",
                discussion: """
                    It reads the file from the branch sweeps of --repository (default: GITHUB_REPOSITORY, else \
                    rule-codes/.github) through gh, with GH_TOKEN. When the file cannot be read, as before a platform's \
                    first sweep, it writes {} and says so. The exit status is 0 when the file is written, 2 when it \
                    could not be written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "platform", help: .init(abstract: "The platform of the sweep, as its record names it."))
                Command::Command.Option(\.repository, name: .long(.literal("repository")), placeholder: "owner/name", help: .init(abstract: "The repository whose branch sweeps holds the state."))
                Command::Command.Option(\.into, name: .long(.literal("into")), placeholder: "file", help: .init(abstract: "The file to write (default: work/last.json)."))
            }
        }

        package static func path(repository: Swift.String, platform: Swift.String) -> Swift.String {
            "repos/\(repository)/contents/state/\(platform).json?ref=sweeps"
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard !platform.isEmpty else { throw .configuration("--platform names no platform") }
                let named = repository.isEmpty ? (Environment.read("GITHUB_REPOSITORY") ?? "") : repository
                let owner = named.isEmpty ? "\(Rule.organization)/.github" : named
                let text: Swift.String
                do throws(Rule::Rule.Error) {
                    text = try await Rule.Application.Sweep.Heads.gh(["api", "-H", "Accept: application/vnd.github.raw", Self.path(repository: owner, platform: platform)])
                } catch {
                    Console.Output.error("state/\(platform).json of \(owner) cannot be read; the last sweep is {}: \(error)\n")
                    try Rule.Application.Compose.write("{}\n", at: into)
                    return
                }
                try Rule.Application.Compose.make(Rule.Application.Sweep.Heads.directory(of: into))
                try Rule.Application.Compose.write(text, at: into)
            } catch {
                Console.Output.error("rule codes sweep last: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
