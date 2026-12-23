#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import JSON
    import Process
    package import Rule
    import Rule_Composition

    extension Rule.Application.Fork {
        package struct Issues: Sendable, Command::Command.`Protocol` {
            package var compared: Swift.String
            package var work: Swift.String
            package var run: Swift.String
            package var summary: Swift.String

            package init(
                compared: Swift.String = "work/compared.txt",
                work: Swift.String = "work",
                run: Swift.String = "",
                summary: Swift.String = ""
            ) {
                self.compared = compared
                self.work = work
                self.run = run
                self.summary = summary
            }
        }
    }

    extension Rule.Application.Fork.Issues {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "issues",
                abstract: "Open an issue on each fork whose upstream's newer tag declares what the fork lacks.",
                discussion: """
                    Each line "owner/name matches latest" of --compared (as `rule codes fork upstreams` writes it) is a \
                    fork, and <work>/surface-<name>.jsonl its gaps. Each gap of kind missing or spi that the README does \
                    not list is new; a fork with a new gap gets one issue per tag, named "Upstream <latest> declares \
                    <count> public or SPI declarations the fork lacks", unless an issue, open or closed, whose title \
                    starts with "Upstream <latest> " is there. --run is the address of the run that found them. Without \
                    GH_TOKEN no issue is opened: a warning names the fork and the issue goes to --summary. It reads and \
                    writes through gh. The exit status is 0 when each issue was opened or was there, 2 otherwise.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.compared, name: .long(.literal("compared")), placeholder: "file", help: .init(abstract: "The forks compared with a newer tag (default: work/compared.txt)."))
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "Where the gaps are (default: work)."))
                Command::Command.Option(\.run, name: .long(.literal("run")), placeholder: "address", help: .init(abstract: "The address of the run that found the gaps."))
                Command::Command.Option(\.summary, name: .long(.literal("summary")), placeholder: "file", help: .init(abstract: "Where an issue goes when GH_TOKEN is not set."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let rows = Rule.CI.Command.text(atPath: compared).map(Rule.Application.Fork.Upstreams.rows) ?? []
            let token = !(Environment.read("GH_TOKEN") ?? "").isEmpty
            var failed = false
            for row in rows {
                let name = Rule.Application.Fork.Upstreams.name(of: row.repository)
                let gaps = (Rule.CI.Command.text(atPath: "\(work)/surface-\(name).jsonl") ?? "")
                    .split(separator: "\n").compactMap { Rule.Application.Sweep.Start.parsed(Swift.String($0)) }
                let new = Self.new(gaps)
                print("\(row.repository) against \(row.latest): \(new.count) new public or SPI declarations")
                guard !new.isEmpty else { continue }
                let title = Self.title(row, count: new.count)
                let body = Self.body(row, gaps: new, run: run)
                do throws(Rule::Rule.Error) {
                    guard token else {
                        print("::warning::GH_TOKEN is not set: no issue opened on \(row.repository); the issue is in the run's summary")
                        try append("### \(row.repository): \(title)\n\(body)", to: summary)
                        continue
                    }
                    let file = "\(work)/issue-\(name).md"
                    try Rule.Application.Compose.write(body, at: file)
                    let listed = await Rule.Application.Sweep.Claim.gh(["api", "repos/\(row.repository)/issues?state=all&per_page=100"])
                    guard listed.code == 0 else { throw .process("cannot read the issues of \(row.repository)") }
                    if Self.known(Rule.Application.Sweep.Start.parsed(listed.out), latest: row.latest) {
                        print("\(row.repository) has an issue for \(row.latest) already")
                        continue
                    }
                    let opened = await Rule.Application.Sweep.Claim.gh([
                        "api", "repos/\(row.repository)/issues", "-f", "title=\(title)", "-F", "body=@\(file)",
                    ])
                    guard opened.code == 0 else { throw .process("cannot open an issue on \(row.repository)") }
                    print("opened \(Swift.String(Rule.Application.Sweep.Start.parsed(opened.out)?["html_url"] ?? .null))")
                } catch {
                    Console.Output.error("rule codes fork issues: \(error)\n")
                    failed = true
                }
            }
            if failed { Process.Exit.normal(2) }
        }

        func append(_ text: Swift.String, to file: Swift.String) throws(Rule::Rule.Error) {
            guard !file.isEmpty else { return print(text) }
            let path = try Rule.Application.Compose.path(file)
            let earlier = File.System.Stat.exists(at: path) ? try Rule::Rule.Composition.text(at: path) : ""
            try Rule.Application.Compose.write(earlier + text, at: file)
        }

        static func new(_ gaps: [JSON]) -> [JSON] {
            gaps.filter { gap in
                let kind = Swift.String(gap["kind"])
                return gap["listed"] == .bool(false) && (kind == "missing" || kind == "spi")
            }
        }

        static func title(_ row: Rule.Application.Fork.Grew.Row, count: Swift.Int) -> Swift.String {
            "Upstream \(row.latest) declares \(count) public or SPI declarations the fork lacks"
        }

        static func body(_ row: Rule.Application.Fork.Grew.Row, gaps: [JSON], run: Swift.String) -> Swift.String {
            var text = "The upstream's tag `\(row.latest)` is newer than `\(row.matches)`, the version this fork matches.\n"
            text += "`rule codes fork surface --tag \(row.latest)` finds these declarations of the tag that the fork lacks and its README does not list:\n\n"
            for gap in gaps {
                let group = Swift.String(gap["group"])
                let spi = group.isEmpty ? "" : " (SPI \(group))"
                text += "- \(Swift.String(gap["kind"])) `\(Swift.String(gap["module"])).\(Swift.String(gap["symbol"]))`\(spi): \(Swift.String(gap["upstreamDeclaration"]))\n"
            }
            text += "\nFound by the census workflow, run \(run).\n"
            return text
        }

        static func known(_ issues: JSON?, latest: Swift.String) -> Swift.Bool {
            (issues?.array ?? []).contains { Swift.String($0["title"]).hasPrefix("Upstream \(latest) ") }
        }
    }
#endif
