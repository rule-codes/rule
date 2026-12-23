#if Command
    package import Command
    import Console
    import Process
    package import Rule

    extension Rule.Application.Sweep {
        package struct Within: Sendable, Command::Command.`Protocol` {
            package var image: Swift.String
            package var packages: [Swift.String]
            package var environment: [Swift.String]
            package var mounts: [Swift.String]
            package var program: [Swift.String]

            package init(
                image: Swift.String = "",
                packages: [Swift.String] = [],
                environment: [Swift.String] = [],
                mounts: [Swift.String] = [],
                program: [Swift.String] = []
            ) {
                self.image = image
                self.packages = packages
                self.environment = environment
                self.mounts = mounts
                self.program = program
            }
        }
    }

    extension Rule.Application.Sweep.Within {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "within",
                abstract: "Run a program of the working folder in a Docker image, and give what it writes back to the caller.",
                discussion: """
                    The working folder is mounted at its own path and is the folder the program runs in. Before it runs, \
                    libsqlite3-dev and each --package are installed with apt, and git trusts every checkout. The program \
                    gets each --environment variable by name, with the value it has here. What it writes in the working \
                    folder belongs to the user that runs the command. Write `--` before the program. The exit status is \
                    the program's, or 2 when it could not run.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.image, name: .long(.literal("image")), placeholder: "image", help: .init(abstract: "The Docker image."))
                Command::Command.Option<Self, Swift.String>.Many(
                    \.packages,
                    name: .long(.literal("package")),
                    placeholder: "package",
                    help: .init(abstract: "One more apt package the program needs. Repeat it.")
                )
                Command::Command.Option<Self, Swift.String>.Many(
                    \.environment,
                    name: .long(.literal("environment")),
                    placeholder: "name",
                    help: .init(abstract: "A variable the program gets. Repeat it.")
                )
                Command::Command.Option<Self, Swift.String>.Many(
                    \.mounts,
                    name: .long(.literal("mount")),
                    placeholder: "folder:path",
                    help: .init(abstract: "A folder of the working folder, made when it does not exist, that the program finds at this path. Repeat it.")
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.program,
                    name: "program",
                    placeholder: "program",
                    help: .init(abstract: "The program, a file of the working folder, and its arguments.")
                )
            }
        }

        package var container: Rule.Application.Sweep.Container {
            .init(image: image, packages: ["libsqlite3-dev"] + packages, naming: false, environment: environment, network: false, mounts: mounts)
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard !image.isEmpty, let first = program.first else { throw .configuration("--image and a program are needed") }
                _ = try await container.pull()
                let path = try Rule.Application.Conformances.absolute(first)
                Process.Exit.normal(try await container.run(path, Swift.Array(program.dropFirst())))
            } catch {
                Console.Output.error("rule codes sweep within: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
