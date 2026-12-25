#if Command
    package import Command
    import Console
    import File_System
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition

    extension Rule.Application.Sweep {
        package struct Devices: Sendable, Command::Command.`Protocol` {
            package var repositories: Swift.String
            package var platforms: Swift.String
            package var output: Swift.String

            package init(repositories: Swift.String = "", platforms: Swift.String = "ios tvos watchos visionos", output: Swift.String = "") {
                self.repositories = repositories
                self.platforms = platforms
                self.output = output
            }
        }
    }

    extension Rule.Application.Sweep.Devices {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "devices",
                abstract: "Check the input of a sweep of Apple's devices and write its platforms as a JSON array.",
                discussion: """
                    --repositories must name at least one repository; --platforms (separated by spaces) may name only \
                    ios, tvos, watchos and visionos. It adds the line platforms=[...] to --output (GitHub's step \
                    outputs), or prints it without --output. The exit status is 0 when the line is written, 1 when the \
                    input is refused, with the reason, and 2 when the line could not be written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.repositories, name: .long(.literal("repositories")), placeholder: "name ...", help: .init(abstract: "The repositories to build, separated by spaces."))
                Command::Command.Option(\.platforms, name: .long(.literal("platforms")), placeholder: "platform ...", help: .init(abstract: "The platforms, separated by spaces."))
                Command::Command.Option(\.output, name: .long(.literal("output")), placeholder: "file", help: .init(abstract: "A file of step outputs to add platforms to."))
            }
        }

        package static let known: [Swift.String] = ["ios", "tvos", "watchos", "visionos"]

        package static func line(repositories: Swift.String, platforms: Swift.String) -> (line: Swift.String?, refused: Swift.String?) {
            guard repositories.contains(where: { $0 != " " }) else { return (nil, "name at least one repository") }
            var chosen: [JSON] = []
            for platform in platforms.split(separator: " ").map(Swift.String.init) {
                guard known.contains(platform) else { return (nil, "\(platform) is none of ios, tvos, watchos and visionos") }
                chosen.append(.string(platform))
            }
            return ("platforms=\(JSON.array(chosen).serialize())\n", nil)
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let checked = Self.line(repositories: repositories, platforms: platforms)
            guard let line = checked.line else {
                Console.Output.error("::error::\(checked.refused ?? "")\n")
                Process.Exit.normal(1)
            }
            do throws(Rule::Rule.Error) {
                guard !output.isEmpty else {
                    print(line, terminator: "")
                    return
                }
                let path = try Rule.Application.Compose.path(output)
                let earlier = File.System.Stat.exists(at: path) ? try Rule::Rule.Composition.text(at: path) : ""
                try Rule.Application.Compose.write(earlier + line, at: output)
            } catch {
                Console.Output.error("rule codes sweep devices: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
