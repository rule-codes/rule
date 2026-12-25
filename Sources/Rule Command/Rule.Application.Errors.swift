#if Command
    package import Command
    import Console
    import File_System
    import Process
    import Process_Current
    package import Rule

    extension Rule.Application {
        package struct Errors: Sendable, Command::Command.`Protocol` {
            package var repositories: [Swift.String]
            package var among: [Swift.String]
            package var into: Swift.String

            package init(repositories: [Swift.String] = [], among: [Swift.String] = [], into: Swift.String = "composition") {
                self.repositories = repositories
                self.among = among
                self.into = into
            }
        }
    }

    extension Rule.Application.Errors {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "errors",
                abstract: "Name every compile error in one run: of the package in the current directory, or of changed packages and those that use them.",
                discussion: """
                    Builds the sources and the tests in release, with every trait on, as rule codes test does. When that \
                    build fails it builds each target by itself, from low to high, so that an error in one does not hide \
                    the errors of the others. It prints one line for each error with its file and line, each error once, \
                    and one line for each target it could not judge because a target below it does not compile. A target \
                    whose files the first build's errors name is not built again. The last \
                    line has the count and the seconds, with the part that went to the dependencies. The second package \
                    of tests is judged too when Tests/Package.swift is there. The build's own output goes to standard \
                    error. The exit status is 1 when there is an error, else 0. With packages given, each a checkout's \
                    directory or the name of a repository in rule-codes, it judges those instead: it writes one package \
                    of them into --into, as rule codes compose does, and builds that in debug. --among <directory> adds \
                    each package in that directory whose manifest names a given one, so that a change to a public \
                    interface shows what it breaks: rule codes errors ../sql --among .. --among ../../rule-works. It reads \
                    checkouts, not census, because census's public record leaves out private packages.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option<Self, Swift.String>.Many(
                    \.among,
                    name: .long(.literal("among")),
                    placeholder: "directory",
                    help: .init(abstract: "Judge each package in this directory too that depends on a given one. Repeat it.")
                )
                Command::Command.Option(
                    \.into,
                    name: .long(.literal("into")),
                    placeholder: "directory",
                    help: .init(abstract: "With packages given, the directory to write the package of them into (default: composition).")
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.repositories,
                    name: "packages",
                    placeholder: "package",
                    arity: .atLeast(0),
                    help: .init(abstract: "A changed package: a checkout's directory, or the name of a repository in rule-codes.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            guard repositories.isEmpty else {
                let found = try await Found(of: repositories, among: among, into: into)
                found.show()
                if !found.isClean { Process.Exit.normal(1) }
                return
            }
            guard among.isEmpty else { throw .configuration("--among goes with a changed package") }
            var isClean = true
            for directory in [".", "Tests"] {
                guard File.System.Stat.exists(at: try Rule.Application.Compose.path("\(directory)/Package.swift")) else { continue }
                let found = try await Found(in: directory)
                found.show()
                isClean = isClean && found.isClean
            }
            if !isClean { Process.Exit.normal(1) }
        }
    }
#endif
