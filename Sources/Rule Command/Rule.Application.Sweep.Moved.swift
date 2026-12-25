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
        package struct Moved: Sendable, Command::Command.`Protocol` {
            package var heads: Swift.String
            package var held: Swift.String
            package var output: Swift.String

            package init(heads: Swift.String = "work/heads.json", held: Swift.String = "", output: Swift.String = "") {
                self.heads = heads
                self.held = held
                self.output = output
            }
        }
    }

    extension Rule.Application.Sweep.Moved {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "moved",
                abstract: "Name the repositories whose pushed head differs from the head a census holds.",
                discussion: """
                    --heads is the file `rule codes sweep heads` writes. --held is what a census answers when asked what \
                    it holds, {"reader": 3, "heads": {"owner/name": "<commit>"}}, as a file; without \
                    it every repository moved. Names are compared as GitHub compares them, without case. One line goes to \
                    standard output: how many repositories moved. With --output, the lines count=<number> and \
                    names=["owner/name", ...] are added to that file, as GitHub's step outputs take them. The exit status \
                    is 0 when the repositories are named, 2 when the heads or the held state could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.heads, name: .long(.literal("heads")), placeholder: "file", help: .init(abstract: "The heads of the sweep (default: work/heads.json)."))
                Command::Command.Option(\.held, name: .long(.literal("held")), placeholder: "file", help: .init(abstract: "What the census holds; every repository moved without it."))
                Command::Command.Option(\.output, name: .long(.literal("output")), placeholder: "file", help: .init(abstract: "A file of step outputs to add count and names to."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                let pushed = try Rule.Application.Sweep.read(heads)
                let holding: JSON? = held.isEmpty ? nil : try Rule.Application.Sweep.read(held)
                let names = Self.names(pushed: pushed, held: holding)
                print("\(names.count) repositories differ from what the census holds")
                guard !output.isEmpty else { return }
                let path = try Rule.Application.Compose.path(output)
                let earlier = File.System.Stat.exists(at: path) ? try Rule::Rule.Composition.text(at: path) : ""
                try Rule.Application.Compose.write(earlier + Self.lines(names), at: output)
            } catch {
                Console.Output.error("rule codes sweep moved: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        static func names(pushed: JSON, held: JSON?) -> [Swift.String] {
            var known: [Swift.String: Swift.String] = [:]
            for (name, sha) in held?["heads"].object ?? [] {
                known[name.lowercased()] = Swift.String(sha)
            }
            return (pushed.array ?? []).compactMap { head in
                let name = "\(Swift.String(head["owner"]))/\(Swift.String(head["name"]))"
                return known[name.lowercased()] == Swift.String(head["sha"]) ? nil : name
            }
        }

        static func lines(_ names: [Swift.String]) -> Swift.String {
            "count=\(names.count)\nnames=\(JSON.array(names.map { JSON(stringLiteral: $0) }).serialize())\n"
        }
    }
#endif
