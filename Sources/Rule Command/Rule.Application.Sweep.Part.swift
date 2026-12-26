#if Command
    package import Command
    import Console
    import File_System
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Sweep

    extension Rule.Application.Sweep {
        package struct Part: Sendable, Command::Command.`Protocol` {
            package var part: Swift.String
            package var work: Swift.String
            package var rule: Swift.String
            package var platform: Swift.String
            package var configuration: Swift.String
            package var rounds: Swift.Int
            package var deadline: Swift.Int
            package var untested: [Swift.String]
            package var untraited: [Swift.String]
            package var defaults: Swift.Bool
            package var listing: Swift.Int
            package var alone: Swift.Int
            package var chunk: Swift.Int
            internal var chunkTimeout: Swift.Int
            package var silence: Swift.Int
            package var image: Swift.String
            package var container: Swift.String
            package var seccomp: Swift.String

            package init(
                part: Swift.String = "",
                work: Swift.String = "work",
                rule: Swift.String = "",
                platform: Swift.String = "",
                configuration: Swift.String = "debug",
                rounds: Swift.Int = 16,
                deadline: Swift.Int = 18000,
                untested: [Swift.String] = [],
                untraited: [Swift.String] = [],
                defaults: Swift.Bool = false,
                listing: Swift.Int = 900,
                alone: Swift.Int = 1800,
                chunk: Swift.Int = 25,
                chunkTimeout: Swift.Int = 2400,
                silence: Swift.Int = 900,
                image: Swift.String = "",
                container: Swift.String = "",
                seccomp: Swift.String = ""
            ) {
                self.part = part
                self.work = work
                self.rule = rule
                self.platform = platform
                self.configuration = configuration
                self.rounds = rounds
                self.deadline = deadline
                self.untested = untested
                self.untraited = untraited
                self.defaults = defaults
                self.listing = listing
                self.alone = alone
                self.chunk = chunk
                self.chunkTimeout = chunkTimeout
                self.silence = silence
                self.image = image
                self.container = container
                self.seccomp = seccomp
            }
        }
    }

    extension Rule.Application.Sweep.Part {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "part",
                abstract: "Build and test one part of a sweep, with one result for each repository it tests.",
                discussion: """
                    The work directory holds plan.json, heads.json and graph.json. The part's members are fetched at \
                    their heads into <work>/fleet (a checkout there is kept), built with rule codes compose --build \
                    into <work>/composed, and the tests of the repositories it tests run in chunks of --chunk \
                    repositories, each read per test module from its event stream; a repository whose tests failed \
                    there, or gave no result, runs again alone. Each run is kept in attempts, with its kind: passed, \
                    failed, limit, memory, crashed (the compiler), machine, network, or shared (a run with others that \
                    gave no result for it). A test that failed in one and passed in the other makes the repository red \
                    and is named in unstable. A build the machine or the network failed runs again, up to three times, \
                    and so does one in which the compiler crashed, once. A build that is killed or stalls is divided: \
                    each half of the repositories it tests is built on its own, the lighter first, on what is compiled already, until each has a \
                    result or fails by itself. A fork that cannot stand in one graph with the packages beside it is left out and built after them. A repository whose platforms in \
                    graph.json, from its row in rule.codes' inventory, leave out this platform (linux, or apple elsewhere) is built \
                    and its tests are left out, and so are those of each repository --without-tests names. It writes \
                    one line for each repository the part tests to <work>/results.jsonl: name, sha, state, detail, \
                    part, platform, tests and test_seconds; <work>/timing.json; and copies of both named for the part, with \
                    <work>/toolchain-<part>.json, the swift --version line and --image. States: green, red, excepted, \
                    offplatform (this platform is not one of the repository's), notbuilt (a repository it depends on does not compile) and notrun (the part ended first). The part \
                    ends at --deadline seconds after its start. A build, listing or test run that writes no output for \
                    --silence seconds is stopped; a repository whose tests hang this way is red, and its detail names \
                    the last test that started. With --container, the part runs in that Docker image (with libsqlite3-dev) at the same paths, with --image the image's \
                    digest unless given, with five sixths of the machine's memory and its swap, so that a build that needs more is killed and divided \
                    before the machine is lost, and what it writes belongs to the user that runs the command. The exit status is 0 when the \
                    results are written, 2 when the work directory could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
                Command::Command.Option(\.rule, name: .long(.literal("rule")), placeholder: "file", help: .init(abstract: "The rule program compose runs as (default: this program)."))
                Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "name", help: .init(abstract: "The platform the results name (default: linux, macos or windows)."))
                Command::Command.Option(\.configuration, name: .long(.literal("configuration")), placeholder: "debug|release", help: .init(abstract: "The build configuration (default: debug)."))
                Command::Command.Option(\.rounds, name: .long(.literal("rounds")), placeholder: "count", help: .init(abstract: "The builds compose may try (default: 16)."))
                Command::Command.Option(\.deadline, name: .long(.literal("deadline")), placeholder: "seconds", help: .init(abstract: "The seconds the part may take (default: 18000)."))
                Command::Command.Option<Self, Swift.String>.Many(
                    \.untested,
                    name: .long(.literal("without-tests")),
                    placeholder: "repository",
                    help: .init(abstract: "An exception of the platform: build it, and leave its tests out. Repeat it, or name several separated by spaces.")
                )
                Command::Command.Option<Self, Swift.String>.Many(
                    \.untraited,
                    name: .long(.literal("without-traits")),
                    placeholder: "repository",
                    help: .init(abstract: "Turn on this repository's default traits only. Repeat it, or name several separated by spaces.")
                )
                Command::Command.Flag(\.defaults, name: .long(.literal("default-traits")), help: .init(abstract: "Turn on each repository's default traits only."))
                Command::Command.Option(\.listing, name: .long(.literal("list-timeout")), placeholder: "seconds", help: .init(abstract: "The seconds listing the tests may take (default: 900)."))
                Command::Command.Option(
                    \.alone,
                    name: .long(.literal("test-timeout")),
                    placeholder: "seconds",
                    help: .init(abstract: "The seconds one repository's tests may take alone (default: 1800).")
                )
                Command::Command.Option(\.chunk, name: .long(.literal("chunk")), placeholder: "count", help: .init(abstract: "The repositories of one test run (default: 25)."))
                Command::Command.Option(\.chunkTimeout, name: .long(.literal("chunk-timeout")), placeholder: "seconds", help: .init(abstract: "The seconds one test run may take (default: 2400)."))
                Command::Command.Option(
                    \.silence,
                    name: .long(.literal("silence")),
                    placeholder: "seconds",
                    help: .init(abstract: "Stop a build or test that writes no output for this many seconds (default: 900).")
                )
                Command::Command.Option(\.image, name: .long(.literal("image")), placeholder: "name", help: .init(abstract: "The image or machine the part runs on, for its toolchain line."))
                Command::Command.Option(
                    \.container,
                    name: .long(.literal("container")),
                    placeholder: "image",
                    help: .init(abstract: "On Linux, run in this Docker image, with the working folder at its own path (default: here).")
                )
                Command::Command.Option(
                    \.seccomp,
                    name: .long(.literal("seccomp")),
                    placeholder: "file",
                    help: .init(abstract: "With --container, the seccomp profile of the container (default: Docker's).")
                )
                Command::Command.Positional<Self, Swift.String>(\.part, name: "part", placeholder: "part", help: .init(abstract: "The id of the part, as plan.json names it."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            if !container.isEmpty {
                var container = Rule.Application.Sweep.Container(image: container, seccomp: seccomp)
                do throws(Rule::Rule.Error) {
                    container.room = .init(meminfo: try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("/proc/meminfo")))
                    Process.Exit.normal(try await container.run(CommandLine.arguments))
                } catch {
                    Console.Output.error("rule codes sweep part: \(error)\n")
                    Process.Exit.normal(2)
                }
            }
            do throws(Rule::Rule.Error) {
                guard ["debug", "release"].contains(configuration) else {
                    throw .configuration("--configuration is debug or release, not \(configuration)")
                }
                untested = Self.names(untested)
                untraited = Self.names(untraited)
                var run = try Rule.Application.Sweep.Part.Run(self)
                try await run.go()
            } catch {
                Console.Output.error("rule codes sweep part: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }

    extension Rule.Application.Sweep.Part {
        package static func names(_ values: [Swift.String]) -> [Swift.String] {
            values.flatMap { $0.split(whereSeparator: \.isWhitespace).map(Swift.String.init) }
        }
    }
#endif
