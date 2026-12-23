#if Command
    package import Command
    import Console
    import Process
    package import Rule
    import Rule_Break
    import Rule_Limits

    extension Rule.Application {
        package struct Break: Sendable, Command::Command.`Protocol` {
            package var build: Swift.String
            package var bodies: Swift.Bool
            package var unrun: Swift.Bool
            package var json: Swift.Bool

            package init(build: Swift.String = ".build", bodies: Swift.Bool = false, unrun: Swift.Bool = false, json: Swift.Bool = false) {
                self.build = build
                self.bodies = bodies
                self.unrun = unrun
                self.json = json
            }
        }
    }

    extension Rule.Application.Break {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "break",
                abstract: "Say which code no test runs, and which small breaks of the code no test notices.",
                discussion: """
                    Run it in a package directory, on Linux (rule-codes/Issues#270, rules N1 and N2). It first runs the \
                    tests as rule codes coverage does and prints as unrun each stretch of a library target between two \
                    branches that no test ran, with its text; a stretch inside another unrun one is counted and not \
                    printed. The right side of ??, && and || is a stretch of its own. The message of a trap and the body \
                    of a declaration that returns Never are left out. What an exit test ran has run; only the code \
                    between a trap and the end of its stretch is wrongly read as run.

                    It then breaks the code that ran, in a copy of the package: a comparison is shifted (< becomes <=, == \
                    becomes !=), a condition negated, a default returned in place of the value, a call deleted; at most \
                    one break per line, and no call deleted inside hash(into:). All breaks are in one release build, each \
                    behind a number that the tests read from \(Rule::Rule.Break.Switch.variable). A break that the compiler refuses is dropped and the \
                    build goes on. The tests then run once per break, stopped by a limit on processor time and by the \
                    clock; a stopped run has noticed the break. Each break that no test notices is printed as unnoticed, \
                    with its file, line and change. Not broken are default arguments, macros, code inside a closure's \
                    return, a value whose type has no plain default, assert (a release build has none), and reserveCapacity (it changes \
                    only the speed).

                    --bodies breaks whole bodies instead: each function that ran returns a default, or at once. --unrun \
                    stops after the unrun code. --json prints one JSON object per line, processor time in milliseconds. The findings do not change the exit status: it is 0, or 2 \
                    when the package could not be measured.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.build,
                    name: .long(.literal("build")),
                    placeholder: "directory",
                    help: .init(abstract: "The build directory (default: .build); the broken copy is under its folder break.")
                )
                Command::Command.Flag(
                    \.bodies,
                    name: .long(.literal("bodies")),
                    help: .init(abstract: "Break whole function bodies instead of small spots.")
                )
                Command::Command.Flag(
                    \.unrun,
                    name: .long(.literal("unrun")),
                    help: .init(abstract: "Only list the code that no test runs.")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object per line.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                let root = try Rule.Application.Test.Required.here(json: json).root
                let trial = try Trial(root: root, build: build.hasPrefix("/") ? build : "\(root)/\(build)", bodies: bodies)
                let regions = try await trial.regions()
                trial.show(regions, json: json)
                if !unrun { trial.show(try await trial.tried(regions.all), json: json) }
            } catch {
                Console.Output.error("rule codes break: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
