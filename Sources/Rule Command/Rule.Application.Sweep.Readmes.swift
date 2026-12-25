#if Command
    package import Command
    import Console
    import File_System
    import Git
    import JSON
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep {
        @Memberwise
        package struct Readmes: Sendable, Command::Command.`Protocol` {
            package var work: Swift.String = "work"
            package var site: Swift.String = "https://github.com"
            package var run: Swift.String = ""
        }
    }

    extension Rule.Application.Sweep.Readmes {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "readmes",
                abstract: "Commit each README a sweep generated anew to its repository's main, and say so in the sweep's lines.",
                discussion: """
                    The work directory holds the lines readme-<shard>.jsonl and the generated files readmes/<name>.md that \
                    `rule codes sweep reports` wrote, each made of the interface read at the line's commit. Where main \
                    stands at that commit, README.md becomes the generated file in one commit that names itself generated \
                    and changes no other file; GitHub starts no CI run for it. Where main moved, the next sweep makes the README of the new \
                    head. In both cases the line becomes notrun: a README is judged only after the generator had its turn, \
                    so a change of the generator makes no repository red. A README that could not be pushed stays red, with \
                    the reason, and so does one that holds a person's text the generator does not write. PUSH_TOKEN_<ORGANIZATION> \
                    is the token that pushes to an organization, as for `rule codes sweep push`. The exit status is 0 when the \
                    lines are written, 2 when the work directory could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
                Command::Command.Option(
                    \.site,
                    name: .long(.literal("site")),
                    placeholder: "address",
                    help: .init(abstract: "Where the repositories are, as <site>/<owner>/<name> (default: https://github.com).")
                )
                Command::Command.Option(\.run, name: .long(.literal("run")), placeholder: "address", help: .init(abstract: "The address of the workflow run, for the commits."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                try await commit()
            } catch {
                Console.Output.error("rule codes sweep readmes: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        static func message(run: Swift.String) -> Swift.String {
            let made = "Written by `rule codes readme` of rule \(Rule.Application.Version.built.prefix(9)), from the interface the sweep read."
            return "Write README.md again (generated)\n\n\(made)\n" + (run.isEmpty ? "" : "\(run)\n") + "[skip ci]"
        }

        private func commit() async throws(Rule::Rule.Error) {
            let work = try Rule.Application.Sweep.Part.absolute(self.work)
            let push = Rule.Application.Sweep.Push(work: work, site: site)
            await push.authorize()
            let checkouts = "\(work)/readmecheckouts"
            Rule.Application.Sweep.remove(checkouts)
            try Rule.Application.Compose.make(checkouts)
            defer { Rule.Application.Sweep.remove(checkouts) }
            let message = Self.message(run: run)
            for entry in try Rule.Application.Sweep.Graph.entries(of: work).sorted() where entry.hasPrefix("readme-") && entry.hasSuffix(".jsonl") {
                var lines = ""
                for json in try Rule.Application.Sweep.lines("\(work)/\(entry)") {
                    var line: Sweep::Sweep.Readme
                    do throws(JSON.Error) {
                        line = try .init(json: json)
                    } catch {
                        throw .configuration("a line of \(entry) is no README's: \(error)")
                    }
                    let file = "\(work)/readmes/\(line.check.name).md"
                    if line.check.state == .red, File(try Rule.Application.Compose.path(file)).stat.isFile {
                        let outcome = await push.push(
                            line.check.name,
                            owner: line.check.owner,
                            proven: line.check.sha.description,
                            change: .readme(file),
                            message: message,
                            into: checkouts
                        )
                        line = Rule::Rule.Sweep.Reports.readme(line, after: outcome)
                        print("\(line.check.owner)/\(line.check.name)\t\(line.check.state)\t\(line.check.detail)")
                    }
                    lines += line.json.serialize() + "\n"
                }
                try Rule.Application.Compose.write(lines, at: "\(work)/\(entry)")
            }
        }
    }
#endif
