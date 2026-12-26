#if Command
    package import Command
    import Console
    import Git
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep {
        @Memberwise
        package struct List: Sendable, Command::Command.`Protocol` {
            package var snapshot: Swift.String = ""
            package var replaced: [Swift.String] = []
            package var sweeps: Swift.String = "work/sweeps"
        }
    }

    extension Rule.Application.Sweep.List {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "list",
                abstract: "Put a list of commits where a sweep can measure it, and print the digest that names it.",
                discussion: """
                    <snapshot> is the snapshot.json that rule codes tag writes: [{"name", "sha", "role"}], the role being \
                    row, released, outside, or package for a package from outside the fleet, which also has the version \
                    the list was resolved with. A repository outside rule-codes is named owner/name. --replace \
                    name@commit puts another commit in the place of one, which makes another list. The list is written, \
                    sorted by name, to lists/<digest>.json in --sweeps, a checkout of the branch sweeps, where rule codes \
                    sweep keep pushes it from; the digest is the SHA-256 of that file, so one digest is always one list. \
                    A sweep started with the digest as its input list measures the rows, each package and everything \
                    beneath it at the commits and versions of the list, whatever main does meanwhile. The last line is \
                    the digest. The exit status is 0, or 2 when the list is refused or could not be written.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option<Self, Swift.String>.Many(
                    \.replaced,
                    name: .long(.literal("replace")),
                    placeholder: "name@commit",
                    help: .init(abstract: "Put this commit in the place of the list's. Repeat it.")
                )
                Command::Command.Option(
                    \.sweeps,
                    name: .long(.literal("sweeps")),
                    placeholder: "directory",
                    help: .init(abstract: "A checkout of the branch sweeps (default: work/sweeps).")
                )
                Command::Command.Positional<Self, Swift.String>(\.snapshot, name: "snapshot", placeholder: "file", help: .init(abstract: "The list, as rule codes tag writes it."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                let list = try listed()
                let file = try Rule::Rule.Sweep.List.file(list.digest)
                try Rule.Application.Compose.make("\(sweeps)/lists")
                try Rule.Application.Compose.write(list.text, at: "\(sweeps)/\(file)")
                print("\(list.repositories.count) repositories, \(list.rows.count) of them rows, and \(list.versions.count) packages from outside, in \(sweeps)/\(file)")
                print(list.digest)
            } catch {
                Console.Output.error("rule codes sweep list: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        func listed() throws(Rule::Rule.Error) -> Rule::Rule.Sweep.List {
            var list = try Rule::Rule.Sweep.List(json: try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(snapshot)))
            for pair in replaced {
                let parts = pair.split(separator: "@", omittingEmptySubsequences: false).map(Swift.String.init)
                guard parts.count == 2, let sha = Git.Object.ID(rawValue: parts[1]) else { throw .configuration("--replace \(pair) is not name@commit") }
                list = try list.replacing(parts[0], with: sha)
            }
            return list
        }
    }
#endif
