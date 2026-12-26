#if Command
    package import Command
    import Console
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Break
    import Rule_Limits
    import Rule_Reason

    extension Rule.Application {
        @Memberwise
        package struct Break: Sendable, Command::Command.`Protocol` {
            package var build: Swift.String = ".build"
            package var bodies: Swift.Bool = false
            package var unrun: Swift.Bool = false
            package var json: Swift.Bool = false
            package var since: Swift.String = ""
            package var exported: Swift.Bool = false
            package var reasons: Swift.String = Rule::Rule.Reason.file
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
                    one break per line, and no call deleted inside hash(into:) or in a helper that takes its hasher and that only \
                    hash(into:) reaches, in the package and in its tests. Code under an #if that this platform does not \
                    compile is not broken; under a condition that the platform alone does not decide it is. All breaks are in one release build, each \
                    behind a number that the tests read from \(Rule::Rule.Break.Switch.variable). A break that the compiler refuses is dropped and the \
                    build goes on. The tests first run \(Trial.rounds) times with nothing broken, and a test that fails now and then \
                    is printed as unsteady and left out, since its failure says nothing about a break. The tests then run once per break, stopped by a limit on processor time and by the \
                    clock; a stopped run has noticed the break. What a run started \
                    and left behind is ended with it: each process of its session or with its mark in the environment. A break that no test noticed is tried again in a debug build, \
                    where the tests under #if DEBUG and the asserts of the code exist; only what no test notices there either \
                    counts as unnoticed. Each break that no test notices is printed as unnoticed, \
                    with its file, line and change. Not broken are default arguments, macros, code inside a closure's \
                    return, a value whose type has no plain default, assert (a release build has none), reserveCapacity with the values that only feed it (they change \
                    only the speed), a value that is read only for the debugDescription of an error, also through a private function that puts it there, a bound in a \
                    precondition whose next condition reads an array or a span one past its end and traps, and an underestimatedCount that would become 0, which is a right estimate of any \
                    sequence.

                    Two ways narrow what is broken: --since breaks only on the lines that differ from where the checkout \
                    left the given commit (origin/main for what a push brings), and --public only inside public and open \
                    declarations. With --since, standard output has one line for each unnoticed break, with its file, line and \
                    change, and at the end their number; the rest goes to standard error, and --json is as without it. An unnoticed break is printed with a digest of the exact code of its declaration. A \
                    reason with the claim unnoticeable records why no test can or should notice it; the break is printed \
                    as reasoned once that reason counts.

                    \(Rule.Application.Reasons.help)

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
                Command::Command.Option(
                    \.since,
                    name: .long(.literal("since")),
                    placeholder: "commit",
                    help: .init(abstract: "Break only the lines that differ from where the checkout left the commit.")
                )
                Command::Command.Flag(
                    \.exported,
                    name: .long(.literal("public")),
                    help: .init(abstract: "Break only inside public and open declarations.")
                )
                Command::Command.Option(
                    \.reasons,
                    name: .long(.literal("reasons")),
                    placeholder: "file",
                    help: .init(abstract: "The recorded reasons (default: \(Rule::Rule.Reason.file), when it is there).")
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
                var trial = try Trial(root: root, build: build.hasPrefix("/") ? build : "\(root)/\(build)", bodies: bodies, exported: exported)
                trial.reasons = try Rule.Application.Reasons.read(reasons, in: root, claims: Rule::Rule.Reason.Claim.breaks)
                if !since.isEmpty { trial.changes = try await trial.changes(since: since) }
                let regions = trial.narrowed(try await trial.regions())
                trial.show(regions, json: json)
                if !unrun { trial.show(try await trial.tried(regions.all), json: json) }
            } catch {
                Console.Output.error("rule codes break: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }
#endif
