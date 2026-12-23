#if Command
    package import Command
    import Console
    import Environment
    import Process
    package import Rule

    extension Rule.Application.Sweep {
        package struct Harness: Sendable, Command::Command.`Protocol` {
            package var part: Swift.String
            package var tool: Swift.String
            package var work: Swift.String
            package var rule: Swift.String
            package var platform: Swift.String
            package var configuration: Swift.String
            package var untested: [Swift.String]
            package var untraited: [Swift.String]
            package var defaults: Swift.Bool
            package var map: Swift.String
            package var uses: [Swift.String]

            package init(
                part: Swift.String = "",
                tool: Swift.String = "fix",
                work: Swift.String = "work",
                rule: Swift.String = "",
                platform: Swift.String = "",
                configuration: Swift.String = "debug",
                untested: [Swift.String] = [],
                untraited: [Swift.String] = [],
                defaults: Swift.Bool = false,
                map: Swift.String = "",
                uses: [Swift.String] = []
            ) {
                self.part = part
                self.tool = tool
                self.work = work
                self.rule = rule
                self.platform = platform
                self.configuration = configuration
                self.untested = untested
                self.untraited = untraited
                self.defaults = defaults
                self.map = map
                self.uses = uses
            }
        }
    }

    extension Rule.Application.Sweep.Harness {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "harness",
                abstract: "Change the repositories one part of a sweep tests with a tool, and keep each change only when it is proven.",
                discussion: """
                    The work directory holds plan.json, heads.json and graph.json. The part's members are fetched at \
                    their heads into <work>/fleet. --tool says what changes them: fix is rule codes lint --fix; uses \
                    changes nothing, builds the part once with deprecations as warnings and writes every use of an old \
                    name to <work>/uses-<platform>-<part>.txt; rename applies those uses with rule codes rename, or, with \
                    --map, the exact renames of the map (as rule codes rename --map reads it) without a build of the uses; retire \
                    deletes with rule codes retire each forwarder no use still names. With the uses of a uses run of the \
                    whole fleet in <work>/uses/*.txt, retire may delete in any repository; without them, only in one that \
                    no other repository uses; conformances writes the findings of rule codes conformances with its \
                    --write. Each repository is linted before and after its change; a change outside \
                    Tests is compared with the head's public interface by SwiftPM's API digester (not for retire). The \
                    part is then built and tested as rule codes sweep part does; a changed repository whose only errors \
                    are unused public imports gets them lowered to plain imports, and the part is built once more. A \
                    change is kept when every lint was measured, the interface is the same, the part built and tested it, \
                    no rule's count rose and the count of errors and warnings fell (rename and conformances need not \
                    lower it). It writes \
                    one line for each repository to <work>/harness-<part>.jsonl and each kept change as \
                    <work>/patches/<repository>.patch, with the logs in <work>/harnesslogs. The exit status is 0 when the \
                    lines are written, 2 when the work directory could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.tool,
                    name: .long(.literal("tool")),
                    placeholder: "fix|uses|rename|retire|conformances",
                    help: .init(abstract: "The tool that changes each repository (default: fix).")
                )
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
                Command::Command.Option(\.rule, name: .long(.literal("rule")), placeholder: "file", help: .init(abstract: "The rule program the tools run as (default: this program)."))
                Command::Command.Option(
                    \.platform,
                    name: .long(.literal("platform")),
                    placeholder: "name",
                    help: .init(abstract: "The platform the part builds for (default: linux, macos or windows).")
                )
                Command::Command.Option(\.configuration, name: .long(.literal("configuration")), placeholder: "debug|release", help: .init(abstract: "The build configuration (default: debug)."))
                Command::Command.Option<Self, Swift.String>.Many(
                    \.untested,
                    name: .long(.literal("without-tests")),
                    placeholder: "repository",
                    help: .init(abstract: "An exception of the platform: build it, and leave its tests out. Repeat it.")
                )
                Command::Command.Option<Self, Swift.String>.Many(
                    \.untraited,
                    name: .long(.literal("without-traits")),
                    placeholder: "repository",
                    help: .init(abstract: "Turn on this repository's default traits only. Repeat it.")
                )
                Command::Command.Option(
                    \.map,
                    name: .long(.literal("map")),
                    placeholder: "file",
                    help: .init(
                        abstract: "For rename: a file of exact renames, one `<kind>: <old> => <new>` a line, as rule codes rename --map reads it; or the lines themselves, separated by semicolons."
                    )
                )
                Command::Command.Option<Self, Swift.String>.Many(
                    \.uses,
                    name: .long(.literal("uses")),
                    placeholder: "runs",
                    help: .init(abstract: "For retire: the workflow runs (ids, separated by spaces) of the tool uses whose artifacts gh downloads into <work>/uses, from GITHUB_REPOSITORY.")
                )
                Command::Command.Flag(\.defaults, name: .long(.literal("default-traits")), help: .init(abstract: "Turn on each repository's default traits only."))
                Command::Command.Positional<Self, Swift.String>(\.part, name: "part", placeholder: "part", help: .init(abstract: "The id of the part, as plan.json names it."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard ["fix", "uses", "rename", "retire", "conformances"].contains(tool) else {
                    throw .configuration("--tool is fix, uses, rename, retire or conformances, not \(tool)")
                }
                guard map.isEmpty || tool == "rename" else {
                    throw .configuration("--map is for the tool rename, not \(tool)")
                }
                guard ["debug", "release"].contains(configuration) else {
                    throw .configuration("--configuration is debug or release, not \(configuration)")
                }
                if let lines = Self.renames(map) {
                    try Rule.Application.Compose.write(lines, at: "\(work)/map.txt")
                    map = "\(work)/map.txt"
                }
                try await download()
                var run = try Run(self)
                try await run.go()
            } catch {
                Console.Output.error("rule codes sweep harness: \(error)\n")
                Process.Exit.normal(2)
            }
        }
    }

    extension Rule.Application.Sweep.Harness {
        package static func renames(_ map: Swift.String) -> Swift.String? {
            guard map.contains("=>") else { return nil }
            return map.split(separator: ";").map { $0.drop(while: \.isWhitespace) + "\n" }.joined()
        }

        private func download() async throws(Rule::Rule.Error) {
            let runs = uses.flatMap { $0.split(separator: " ").map(Swift.String.init) }
            guard !runs.isEmpty else { return }
            guard let repository = Environment.read("GITHUB_REPOSITORY") else { throw .configuration("--uses needs GITHUB_REPOSITORY") }
            for run in runs {
                let folder = "\(work)/uses/\(run)"
                try Rule.Application.Compose.make(folder)
                let code = try await Rule.Application.Sweep.Build.spawn(["gh", "run", "download", run, "-R", repository, "-p", "uses-*", "-D", folder])
                guard code == 0 else { throw .process("gh cannot download the uses of run \(run)") }
            }
        }
    }
#endif
