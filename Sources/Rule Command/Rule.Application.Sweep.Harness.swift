public import Command
import Console
import Process
public import Rule

extension Rule.Application.Sweep {
    /// `rule codes sweep harness`: the harness of rule#41, step B, for one part of a sweep's plan. A tool changes
    /// the repositories the part tests; a change is kept only when it is proven.
    public struct Harness: Sendable, Command::Command.`Protocol` {
        public var part: Swift.String
        public var tool: Swift.String
        public var work: Swift.String
        public var rule: Swift.String
        public var platform: Swift.String
        public var configuration: Swift.String
        public var untested: [Swift.String]
        public var untraited: [Swift.String]
        public var defaults: Swift.Bool

        public init(
            part: Swift.String = "",
            tool: Swift.String = "fix",
            work: Swift.String = "work",
            rule: Swift.String = "",
            platform: Swift.String = "",
            configuration: Swift.String = "debug",
            untested: [Swift.String] = [],
            untraited: [Swift.String] = [],
            defaults: Swift.Bool = false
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
        }
    }
}

extension Rule.Application.Sweep.Harness {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "harness",
            abstract: "Change the repositories one part of a sweep tests with a tool, and keep each change only when it is proven.",
            discussion: """
                The work directory holds plan.json, heads.json and graph.json. The part's members are fetched at \
                their heads into <work>/fleet. --tool says what changes them: fix is rule codes lint --fix; uses \
                changes nothing, builds the part once with deprecations as warnings and writes every use of an old \
                name to <work>/uses-<platform>-<part>.txt; rename applies those uses with rule codes rename; retire \
                deletes with rule codes retire each forwarder no use still names. With the uses of a uses run of the \
                whole fleet in <work>/uses/*.txt, retire may delete in any repository; without them, only in one that \
                no other repository uses. Each repository is linted before and after its change; a change outside \
                Tests is compared with the head's public interface by SwiftPM's API digester (not for retire). The \
                part is then built and tested as rule codes sweep part does; a changed repository whose only errors \
                are unused public imports gets them lowered to plain imports, and the part is built once more. A \
                change is kept when every lint was measured, the interface is the same, the part built and tested it, \
                no rule's count rose and the count of errors and warnings fell (rename need not lower it). It writes \
                one line for each repository to <work>/harness-<part>.jsonl and each kept change as \
                <work>/patches/<repository>.patch, with the logs in <work>/harnesslogs. The exit status is 0 when the \
                lines are written, 2 when the work directory could not be read.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(\.tool, name: .long(.literal("tool")), placeholder: "fix|uses|rename|retire", help: .init(abstract: "The tool that changes each repository (default: fix)."))
            Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
            Command::Command.Option(\.rule, name: .long(.literal("rule")), placeholder: "file", help: .init(abstract: "The rule program the tools run as (default: this program)."))
            Command::Command.Option(\.platform, name: .long(.literal("platform")), placeholder: "name", help: .init(abstract: "The platform the part builds for (default: linux, macos or windows)."))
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
            Command::Command.Flag(\.defaults, name: .long(.literal("default-traits")), help: .init(abstract: "Turn on each repository's default traits only."))
            Command::Command.Positional<Self, Swift.String>(\.part, name: "part", placeholder: "part", help: .init(abstract: "The id of the part, as plan.json names it."))
        }
    }

    public mutating func run() async throws(Rule::Rule.Error) {
        do throws(Rule::Rule.Error) {
            guard ["fix", "uses", "rename", "retire"].contains(tool) else {
                throw .configuration("--tool is fix, uses, rename or retire, not \(tool)")
            }
            guard ["debug", "release"].contains(configuration) else {
                throw .configuration("--configuration is debug or release, not \(configuration)")
            }
            var run = try Run(self)
            try await run.go()
        } catch {
            Console.Output.error("rule codes sweep harness: \(error)\n")
            Process.Exit.normal(2)
        }
    }
}
