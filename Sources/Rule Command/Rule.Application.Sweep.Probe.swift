#if Command
    package import Command
    import Console
    import JSON
    import Process
    import Process_Current
    package import Rule

    extension Rule.Application.Sweep {
        package struct Probe: Sendable, Command::Command.`Protocol` {
            package var heads: Swift.String
            package var into: Swift.String

            package init(heads: Swift.String = "work/heads.json", into: Swift.String = "probe") {
                self.heads = heads
                self.into = into
            }
        }
    }

    extension Rule.Application.Sweep.Probe {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "probe",
                abstract: "Write the work of a probe: one part that tests the first repository of the heads at a commit that does not exist.",
                discussion: """
                    It writes heads.json, plan.json and graph.json into --into. The part `probe` fails to fetch, so rule \
                    writes its notrun result without a build: the result a census must take before a sweep's parts run. \
                    The exit status is 0 when the files are written, 2 when the heads could not be read or name no \
                    repository.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.heads, name: .long(.literal("heads")), placeholder: "file", help: .init(abstract: "The heads of the sweep (default: work/heads.json)."))
                Command::Command.Option(\.into, name: .long(.literal("into")), placeholder: "directory", help: .init(abstract: "The directory to write (default: probe)."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard let work = Self.work(heads: try Rule.Application.Sweep.read(heads)) else {
                    throw .configuration("\(heads) names no repository")
                }
                try Rule.Application.Compose.make(into)
                try Rule.Application.Compose.write(work.heads.serialize(), at: "\(into)/heads.json")
                try Rule.Application.Compose.write(work.plan.serialize(), at: "\(into)/plan.json")
                try Rule.Application.Compose.write(JSON.object([]).serialize(), at: "\(into)/graph.json")
                print("probe: \(Swift.String(work.heads[0]["name"])) at \(Self.missing)")
            } catch {
                Console.Output.error("rule codes sweep probe: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        static let missing = Swift.String(repeating: "0", count: 40)

        static func work(heads: JSON) -> (heads: JSON, plan: JSON)? {
            guard let first = heads.array?.first, let fields = first.object else { return nil }
            let name = first["name"]
            var entries = fields.filter { key, _ in key != "sha" }
            entries.append(("sha", JSON(stringLiteral: missing)))
            let head = JSON.object(entries)
            let plan = JSON.object([
                ("parts", .array([.object([("id", "probe"), ("members", .array([name])), ("tested", .array([name]))])]))
            ])
            return (.array([head]), plan)
        }
    }
#endif
