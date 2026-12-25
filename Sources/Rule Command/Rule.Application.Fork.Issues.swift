#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Composition
    import Rule_Fork

    extension Rule.Application.Fork {
        package struct Issues: Sendable, Command::Command.`Protocol` {
            package var grew: Swift.String
            package var compared: Swift.String
            package var marks: Swift.String
            package var work: Swift.String
            package var run: Swift.String
            package var summary: Swift.String

            package init(
                grew: Swift.String = "work/grew.txt",
                compared: Swift.String = "work/compared.txt",
                marks: Swift.String = "work/compared",
                work: Swift.String = "work",
                run: Swift.String = "",
                summary: Swift.String = ""
            ) {
                self.grew = grew
                self.compared = compared
                self.marks = marks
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
                abstract: "Open an issue on each fork for each tag of its upstream that is newer than the version it matches.",
                discussion: """
                    Each line "owner/name matches latest upstream" of --grew (as `rule codes fork grew` writes it) is a \
                    fork. Each version tag of the upstream after the version the fork matches, up to latest, gets one issue \
                    on the fork, whose title starts with "Upstream <tag> ", unless an issue, open or closed, with that start \
                    is there. The issue says whether files of C, C++, Objective-C or assembly changed since the version \
                    the fork matches, and names each published security advisory of the upstream whose repaired versions hold \
                    the tag. The issue of latest also names what `rule codes fork upstreams` found in \
                    <work>/surface-<name>.jsonl: each gap of kind missing or spi that the README does not list; a fork that \
                    is not in --compared was not compared, and the issue says so. What could not be read is named in the \
                    issue too. --run is the address of the run. Without GH_TOKEN no issue is opened: a warning names the \
                    fork and the issue goes to --summary. A fork without all its issues loses its mark in --marks, so that \
                    the next run names it again. It reads and writes through git and gh. The exit status is 0 when each \
                    issue was opened or was there, or went to the summary, 2 otherwise.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.grew, name: .long(.literal("grew")), placeholder: "file", help: .init(abstract: "The forks whose upstream grew (default: work/grew.txt)."))
                Command::Command.Option(\.compared, name: .long(.literal("compared")), placeholder: "file", help: .init(abstract: "The forks compared with a newer tag (default: work/compared.txt)."))
                Command::Command.Option(\.marks, name: .long(.literal("marks")), placeholder: "directory", help: .init(abstract: "The marks of the forks compared (default: work/compared)."))
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "Where the gaps are (default: work)."))
                Command::Command.Option(\.run, name: .long(.literal("run")), placeholder: "address", help: .init(abstract: "The address of the run that found the tags."))
                Command::Command.Option(\.summary, name: .long(.literal("summary")), placeholder: "file", help: .init(abstract: "Where an issue goes when GH_TOKEN is not set."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            func rows(_ file: Swift.String) -> [Rule.Application.Fork.Grew.Row] {
                Rule.CI.Command.text(atPath: file).map(Rule.Application.Fork.Upstreams.rows) ?? []
            }
            let measured = Swift.Set(rows(compared).map(\.repository))
            let token = !(Environment.read("GH_TOKEN") ?? "").isEmpty
            var failed = false
            for row in rows(grew) where Release.newer(row.latest, than: row.matches) {
                do throws(Rule::Rule.Error) {
                    try await open(row, isCompared: measured.contains(row.repository), token: token)
                    if !token { unmark(row) }
                } catch {
                    Console.Output.error("rule codes fork issues: \(error)\n")
                    unmark(row)
                    failed = true
                }
            }
            if failed { Process.Exit.normal(2) }
        }

        private func unmark(_ row: Rule.Application.Fork.Grew.Row) {
            Rule.Application.Sweep.remove("\(marks)/\(Rule.Application.Fork.Upstreams.name(of: row.repository))")
        }

        private func open(_ row: Rule.Application.Fork.Grew.Row, isCompared: Swift.Bool, token: Swift.Bool) async throws(Rule::Rule.Error) {
            let name = Rule.Application.Fork.Upstreams.name(of: row.repository)
            var known: JSON?
            if token {
                let listed = await Rule.Application.Sweep.Claim.gh(["api", "repos/\(row.repository)/issues?state=all&per_page=100"])
                guard listed.code == 0 else {
                    throw .process("cannot read the issues of \(row.repository), whose upstream has \(row.latest); are issues switched on there?\(Self.refusal(listed.out))")
                }
                known = Rule.Application.Sweep.Start.parsed(listed.out)
            }
            let gaps = (Rule.CI.Command.text(atPath: "\(work)/surface-\(name).jsonl") ?? "")
                .split(separator: "\n").compactMap { Rule.Application.Sweep.Start.parsed(Swift.String($0)) }
            for release in await releases(of: row) {
                if Self.known(known, latest: release.tag) {
                    print("\(row.repository) has an issue for \(release.tag) already")
                    continue
                }
                let title = Self.title(row, release)
                let body = Self.body(row, release, gaps: isCompared ? Self.new(gaps) : nil, run: run)
                guard token else {
                    print("::warning::GH_TOKEN is not set: no issue opened on \(row.repository); the issue is in the run's summary")
                    try append("### \(row.repository): \(title)\n\(body)", to: summary)
                    continue
                }
                let file = "\(work)/issue-\(name).md"
                try Rule.Application.Compose.write(body, at: file)
                let opened = await Rule.Application.Sweep.Claim.gh([
                    "api", "repos/\(row.repository)/issues", "-f", "title=\(title)", "-F", "body=@\(file)",
                ])
                guard opened.code == 0 else { throw .process("cannot open the issue for \(release.tag) on \(row.repository)\(Self.refusal(opened.out))") }
                print("opened \(Swift.String(Rule.Application.Sweep.Start.parsed(opened.out)?["html_url"] ?? .null))")
            }
        }

        func releases(of row: Rule.Application.Fork.Grew.Row) async -> [Release] {
            let clone = "\(work)/tags/\(Rule.Application.Fork.Upstreams.name(of: row.repository))"
            Rule.Application.Sweep.remove(clone)
            defer { Rule.Application.Sweep.remove(clone) }
            func git(_ arguments: [Swift.String]) async -> Swift.String? {
                do throws(Rule::Rule.Error) {
                    let ran = try await Rule.Application.Sweep.Lint.run(["git"] + arguments)
                    return ran.code == 0 ? ran.out : nil
                } catch {
                    return nil
                }
            }
            let listed = await git(["ls-remote", "--tags", "--refs", row.upstream]) ?? ""
            let advisories = await advisories(of: row.upstream)
            var isReady = await git(["init", "--quiet", "--bare", clone]) != nil
            if isReady { isReady = await git(["-C", clone, "remote", "add", "origin", row.upstream]) != nil }
            let fetch = ["-C", clone, "fetch", "--quiet", "--depth", "1", "--filter=blob:none", "origin"]
            if isReady { isReady = await git(fetch + ["refs/tags/\(row.matches):refs/tags/\(row.matches)"]) != nil }
            var releases: [Release] = []
            for tag in Release.tags(listed, after: row.matches, to: row.latest) {
                var native: [Swift.String]?
                if isReady, await git(fetch + ["refs/tags/\(tag):refs/tags/\(tag)"]) != nil {
                    native = await git(["-C", clone, "diff", "--no-renames", "--name-only", "refs/tags/\(row.matches)", "refs/tags/\(tag)"]).map(Release.native)
                }
                releases.append(.init(tag: tag, native: native, advisories: advisories?.filter { $0.isRepaired(by: tag) }))
            }
            return releases
        }

        private func advisories(of upstream: Swift.String) async -> [Advisory]? {
            guard let address = Rule::Rule.Fork.Closure.Upstream(upstream) else { return nil }
            let read = await Rule.Application.Sweep.Claim.gh(["api", "repos/\(address.repository)/security-advisories?state=published&per_page=100"])
            guard read.code == 0, let found = Rule.Application.Sweep.Start.parsed(read.out)?.array else { return nil }
            return found.compactMap(Advisory.init)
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

        static func title(_ row: Rule.Application.Fork.Grew.Row, _ release: Release) -> Swift.String {
            release.advisories?.isEmpty == false
                ? "Upstream \(release.tag) repairs a security fault, and the fork matches \(row.matches)"
                : "Upstream \(release.tag) is newer than \(row.matches), which the fork matches"
        }

        static func body(_ row: Rule.Application.Fork.Grew.Row, _ release: Release, gaps: [JSON]?, run: Swift.String) -> Swift.String {
            var text = "The upstream's tag `\(release.tag)` is newer than `\(row.matches)`, the version this fork matches.\n\n"
            switch release.advisories {
            case nil: text += "Security: the upstream's published advisories could not be read. Look at \(row.upstream)/security/advisories.\n"
            case .some(let found) where found.isEmpty: text += "Security: no published advisory of the upstream names this version as its repair.\n"
            case .some(let found): text += "Security: this version repairs\n\n" + found.map(\.line).joined()
            }
            text += "\n"
            switch release.native {
            case nil: text += "C sources: could not be compared.\n"
            case .some(let paths) where paths.isEmpty: text += "C sources: unchanged since `\(row.matches)`.\n"

            case .some(let paths):
                text += "C sources: \(paths.count) files of C, C++, Objective-C or assembly changed since `\(row.matches)`"
                text += ", such as \(paths.prefix(5).map { "`\($0)`" }.joined(separator: ", ")).\n"
            }
            if release.tag == row.latest { text += "\n" + Self.compared(row, gaps: gaps) }
            text += "\nFound by the census workflow, run \(run).\n"
            return text
        }

        private static func compared(_ row: Rule.Application.Fork.Grew.Row, gaps: [JSON]?) -> Swift.String {
            guard let gaps else { return "Public API: not compared with this tag; the run says why.\n" }
            guard !gaps.isEmpty else { return "Public API: the tag declares nothing that the fork lacks and its README does not list.\n" }
            var text = "Public API: `rule codes fork surface --tag \(row.latest)` finds \(gaps.count) declarations of the tag that the fork lacks and its README does not list:\n\n"
            for gap in gaps {
                let group = Swift.String(gap["group"])
                let spi = group.isEmpty ? "" : " (SPI \(group))"
                text += "- \(Swift.String(gap["kind"])) `\(Swift.String(gap["module"])).\(Swift.String(gap["symbol"]))`\(spi): \(Swift.String(gap["upstreamDeclaration"]))\n"
            }
            return text
        }

        static func refusal(_ answer: Swift.String) -> Swift.String {
            guard let message = Rule.Application.Sweep.Start.parsed(answer)?["message"] else { return "" }
            return "; GitHub answered: \(Swift.String(message))"
        }

        static func known(_ issues: JSON?, latest: Swift.String) -> Swift.Bool {
            (issues?.array ?? []).contains { Swift.String($0["title"]).hasPrefix("Upstream \(latest) ") }
        }
    }
#endif
