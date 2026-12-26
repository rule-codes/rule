#if Command
    package import Command
    import Console
    import File_System
    import Git
    import JSON
    import Package_Manager
    import Package_Manager_Model
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Composition
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep {
        @Memberwise
        package struct Lint: Sendable, Command::Command.`Protocol` {
            package var shard: Swift.Int = 1
            package var work: Swift.String = "work"
            package var rule: Swift.String = ""
            package var inventory: Swift.String = ""
            package var roles: Swift.String = ""
            package var deadline: Swift.Int = 18000
        }
    }

    extension Rule.Application.Sweep.Lint {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "lint",
                abstract: "Lint the repositories of one shard at the sweep's heads.",
                discussion: """
                    The work directory holds lint.json ({"shards": [[names]]}) and heads.json. Each repository of the \
                    shard is fetched into <work>/lintfleet, and two checks run, both as advisory: the lint of the \
                    sources (rule codes ci -- source: swift-format, SwiftLint and rule's own linter) and the repository \
                    rules (rule codes ci -- package validate). A repository whose row in rule.codes' inventory states \
                    ci: per-issue gets the repository rules only. The inventory is fetched once from rule.codes, or read \
                    from --inventory, and both checks read it from <work>/inventory.json; census's roles likewise, from --roles, at \
                    <work>/roles.json. A finding opens no issue: the record keeps each \
                    repository's counts. A repository with an unimported product finding has its dependencies resolved and its \
                    sources linted again, because why a product is needed without an import is read in the dependency's \
                    sources. It writes one line for each repository to <work>/lint-<shard>.jsonl, and each \
                    check's output to <work>/lintlogs. A repository it reaches after --deadline seconds from its start is not \
                    linted and has no line, as one the shard does not hold: a lint line has no state for a lint not run, \
                    and an unmeasured line would clear the counts the record holds. The exit status is 0 when the lines are written, 2 when the work \
                    directory could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
                Command::Command.Option(\.rule, name: .long(.literal("rule")), placeholder: "file", help: .init(abstract: "The rule program the checks run as (default: this program)."))
                Command::Command.Option(\.inventory, name: .long(.literal("inventory")), placeholder: "file", help: .init(abstract: Rule::Rule.Inventory.help))
                Command::Command.Option(\.roles, name: .long(.literal("roles")), placeholder: "file", help: .init(abstract: Rule::Rule.Roles.help))
                Command::Command.Option(\.deadline, name: .long(.literal("deadline")), placeholder: "seconds", help: .init(abstract: "The seconds the shard may take (default: 18000)."))
                Command::Command.Positional<Self, Swift.Int>(\.shard, name: "shard", placeholder: "shard", help: .init(abstract: "The shard, counted from 1."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                try await lint()
            } catch {
                Console.Output.error("rule codes sweep lint: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        func lint() async throws(Rule::Rule.Error) {
            let started = Swift.ContinuousClock.now
            let end = started.advanced(by: .seconds(deadline))
            let work = try Rule.Application.Sweep.Part.absolute(self.work)
            let shards = try Rule.Application.Sweep.read("\(work)/lint.json")["shards"].array ?? []
            guard shard >= 1, shard <= shards.count else { throw .configuration("lint.json has no shard \(shard)") }
            let names = (shards[shard - 1].array ?? []).map { Swift.String($0) }
            let heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
            let fleet = "\(work)/lintfleet"
            let logs = "\(work)/lintlogs"
            try Rule.Application.Compose.make(fleet)
            try Rule.Application.Compose.make(logs)
            let rule = rule.isEmpty ? (CommandLine.arguments.first ?? "rule") : rule
            let document = try await Rule::Rule.Inventory.text(self.inventory)
            let placed = try Rule::Rule.Inventory(Swift.Array(document.utf8))
            let copy = "\(work)/inventory.json"
            try Rule.Application.Compose.write(document, at: copy)
            let roles = "\(work)/roles.json"
            try Rule.Application.Compose.write(try await Rule::Rule.Roles.text(self.roles), at: roles)
            let out = "\(work)/lint-\(shard).jsonl"
            try Rule.Application.Compose.write("", at: out)
            var lines = ""
            var left = 0
            let graph = try Rule.Application.Sweep.Listing(in: work) == nil ? [] : try Rule.Application.Sweep.graph("\(work)/graph.json")
            let version = graph.isEmpty ? "" : try await Rule.Application.Sweep.step(["swift", "--version"], until: end).out
            let measuring = Rule.Application.Sweep.Measuring(
                graph: Dictionary(graph.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first }),
                version: version,
                machine: Rule.Application.Compose.platformName
            )
            let listed = try Rule.Application.Sweep.Listing.Shard(in: work, id: "lint-\(shard)", measuring: measuring, kinds: ["lint"])
            let pinned = Rule.Application.Sweep.Pinned(heads: heads, graph: measuring.graph, directory: "\(work)/lintpinned", versions: listed?.listing.list.resolved)
            let rules = Self.rules
            for name in names {
                let head = heads[name] ?? .init(sha: "")
                let sha = head.sha
                if Swift.ContinuousClock.now >= end {
                    left += 1
                    print("\(name): the shard's time ran out before this repository; it has no line")
                    continue
                }
                let commit = try head.commit(of: name)
                if let kept = try listed?.lines(of: name, owner: head.owner, checks: [("lint", rules)])?.first {
                    lines += kept.reused(at: commit).serialize() + "\n"
                    try Rule.Application.Compose.write(lines, at: out)
                    print("\(name): reused from \(kept.origin.run)")
                    continue
                }
                do throws(Rule::Rule.Error) {
                    try await Rule.Application.Sweep.fetch(name, at: head, into: fleet)
                } catch {
                    try Rule.Application.Compose.write("\(error)\n", at: "\(logs)/\(name).fetch.txt")
                    lines += Rule::Rule.Sweep.Lint.unfetched(name: name, owner: head.owner, sha: commit).json.serialize() + "\n"
                    try Rule.Application.Compose.write(lines, at: out)
                    continue
                }
                let root = "\(fleet)/\(name)"
                let repository = "\(head.owner)/\(name)"
                if placed[repository]?.ci == "per-issue" {
                    let package = try await Rule.Application.Sweep.step(
                        [rule, "codes", "ci", "--", "package", "validate", "--repository", repository, "--root", root, "--inventory", copy],
                        until: end
                    )
                    try Rule.Application.Compose.write(package.out + package.err, at: "\(logs)/\(name).package.txt")
                    if package.late {
                        left += 1
                        print("\(name): \(Self.cut)")
                        Rule.Application.Sweep.remove(root)
                        continue
                    }
                    let detail = "excepted: its inventory row states ci: per-issue, reproducers its own workflow runs one by one"
                    let line = Rule::Rule.Sweep.Lint.excepted(
                        name: name,
                        owner: head.owner,
                        sha: commit,
                        detail: detail,
                        package: package.code,
                        packageFirst: Self.first(package.out + package.err)
                    )
                    lines += line.json.serialize() + "\n"
                    try Rule.Application.Compose.write(lines, at: out)
                    print("\(name): \(detail); package \(package.code)")
                    Rule.Application.Sweep.remove(root)
                    continue
                }
                let t0 = Swift.ContinuousClock.now
                let check = [
                    rule, "codes", "ci", "--", "source", "--repository", repository, "--revision", sha, "--root", root,
                    "--exit-policy", "advisory", "--inventory", copy, "--roles", roles,
                ]
                var source = try await Rule.Application.Sweep.step(check, until: end)
                if !source.late, Self.reading(source.out, root: root).needsDependencies {
                    if listed != nil { try await pinned.pin(root, to: [name], released: false) }
                    let resolve = try await Rule.Application.Sweep.step(
                        ["swift", "package", "resolve", "--enable-all-traits"],
                        in: root,
                        until: Swift.min(end, Swift.ContinuousClock.now.advanced(by: .seconds(1200)))
                    )
                    try Rule.Application.Compose.write(resolve.out + resolve.err, at: "\(logs)/\(name).resolve.txt")
                    for file in [Rule.Application.Sweep.Pinned.file, Rule.Application.Sweep.Pinned.listed] where listed != nil {
                        Rule.Application.Sweep.remove("\(root)/\(file)")
                    }
                    if resolve.code == 0 {
                        source = try await Rule.Application.Sweep.step(check, until: end)
                    } else {
                        print("\(name): swift package resolve ended with \(resolve.code); the lint stands without the dependencies")
                    }
                }
                try Rule.Application.Compose.write(source.out, at: "\(logs)/\(name).source.json")
                try Rule.Application.Compose.write(source.err, at: "\(logs)/\(name).source.txt")
                for line in Self.said(source.err) { print("\(name): \(line)") }
                let package = try await Rule.Application.Sweep.step(
                    [rule, "codes", "ci", "--", "package", "validate", "--repository", repository, "--root", root, "--inventory", copy],
                    until: end
                )
                try Rule.Application.Compose.write(package.out + package.err, at: "\(logs)/\(name).package.txt")
                if source.late || package.late {
                    left += 1
                    print("\(name): \(Self.cut)")
                    Rule.Application.Sweep.remove(root)
                    continue
                }
                let seconds = Swift.Int((Swift.ContinuousClock.now - t0).components.seconds)
                let lint = Self.reading(source.out, root: root)
                let line = lint.line(
                    name: name,
                    owner: head.owner,
                    sha: commit,
                    source: source.code,
                    package: package.code,
                    first: Self.first(source.err),
                    packageFirst: Self.first(package.out + package.err),
                    seconds: seconds
                )
                lines += line.json.serialize() + "\n"
                try listed?.keep(line.json, as: "lint", of: name, owner: head.owner, check: rules)
                try Rule.Application.Compose.write(lines, at: out)
                print("\(name): source \(source.code), package \(package.code), \(line.findings.json.serialize()), unmeasured \(lint.unmeasured.count), \(seconds) s")
                Rule.Application.Sweep.remove(root)
            }
            print("shard \(shard): \(names.count - left) of \(names.count) repositories in \((Swift.ContinuousClock.now - started).components.seconds) s")
        }

        static var rules: Swift.String {
            let listing = Rule.Application.Version.listing
            return listing.isEmpty ? "lint:commit \(Rule.Application.Version.built)" : Rule::Rule.Sweep.Lint.Identity.id(listing: listing)
        }

        static let cut = "the shard's time ran out while this repository was linted; it has no line"

        static func reading(_ text: Swift.String, root: Swift.String) -> Rule::Rule.Sweep.Lint {
            var report: JSON = .null
            do { report = try JSON.parse(text) } catch {}
            return Rule::Rule.Sweep.Lint(report: report, root: root)
        }

        static func said(_ text: Swift.String) -> [Swift.String] {
            text.split(separator: "\n").filter { $0.hasPrefix("rule codes lint: ") }.map(Swift.String.init)
        }

        static func first(_ text: Swift.String) -> Swift.String {
            text.split(separator: "\n").first { !$0.allSatisfy(\.isWhitespace) }.map(Swift.String.init) ?? ""
        }

        static func run(_ program: [Swift.String]) async throws(Rule::Rule.Error) -> (code: Swift.Int, out: Swift.String, err: Swift.String) {
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                let output: Process.Output
                do throws(Process.Error) {
                    output = try Process.Spawn.run(
                        .init(executable: Package.Manager.launcher, arguments: program, environment: Rule.Application.Sweep.Pinned.environment(naming: nil), stdout: .pipe, stderr: .pipe)
                    )
                } catch {
                    throw .process("cannot run \(program.prefix(5).joined(separator: " ")): \(error)")
                }
                let code: Swift.Int
                switch output.status {
                case .exited(let value): code = Swift.Int(value)
                case .signaled(let signal), .stopped(let signal): code = 128 + Swift.Int(signal)
                }
                return (
                    code,
                    Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self),
                    Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
                )
            }
        }
    }
#endif
