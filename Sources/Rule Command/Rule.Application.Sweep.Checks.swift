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
    import Rule_Counted
    import Rule_Sweep
    import Sweep

    extension Rule.Application.Sweep {
        // UNFROZEN: the command will gain options.
        @Memberwise
        package struct Checks: Sendable, Command::Command.`Protocol` {
            package var shard: Swift.Int = 1
            package var work: Swift.String = "work"
            package var rule: Swift.String = ""
            package var hidden: Swift.Bool = false
            package var census: Swift.String = ""
            package var run: Swift.String = ""
            package var deadline: Swift.Int = 18000
            package var image: Swift.String = ""
        }
    }

    extension Rule.Application.Sweep.Checks {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "checks",
                abstract: "Run the checks allocations and validate, and the report unused, of the repositories of one shard at the sweep's heads.",
                discussion: """
                    The work directory holds checks.json ({"shards": [[names]]}, which `rule codes sweep choose \
                    --checks` writes), or hidden.json with --hidden, heads.json and graph.json. Each repository of the shard is fetched into \
                    <work>/checkfleet. For the allocation, hop and hidden-dependency counts its dependencies are taken at their commits of \
                    heads.json, fetched into <work>/pinned and given to SwiftPM as mirrors; a count in which one resolves to \
                    another commit is notrun. These run in it: rule codes allocations --count --json, with one build directory for the \
                    whole shard at <work>/checkbuild, rule codes ci -- package validate (with <work>/inventory.json when the work holds it), and rule codes unused --json with the repository's dependents of graph.json fetched into \
                    <work>/userfleet. It writes one line for each repository to <work>/allocations-<shard>.jsonl, \
                    <work>/validate-<shard>.jsonl, in the shape census record reads, \
                    <work>/unused-<shard>.jsonl, and each command's output to <work>/checklogs. With --census and --run, it \
                    also writes with census report what census post --kind unused sends, to <work>/reports/unused/<name>.json. With --hidden, it runs the \
                    hidden-dependency count and the hop count instead, on any platform: swift build -c release in \
                    <work>/hiddenbuild rule codes hidden --json and, on the same build, rule codes hops --json, with one line for each \
                    repository to <work>/hidden-<shard>.jsonl and to <work>/hops-<shard>.jsonl, from hidden.json. A repository it reaches after --deadline seconds from its start is \
                    not run: each of its lines is notrun. The exit status is 0 when the lines are written, 2 when the work \
                    directory could not be read.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(\.work, name: .long(.literal("work")), placeholder: "directory", help: .init(abstract: "The sweep's work directory (default: work)."))
                Command::Command.Option(\.rule, name: .long(.literal("rule")), placeholder: "file", help: .init(abstract: "The rule program the checks run as (default: this program)."))
                Command::Command.Option(
                    \.census,
                    name: .long(.literal("census")),
                    placeholder: "file",
                    help: .init(abstract: "The census program that writes the unused records; without it no record is written.")
                )
                Command::Command.Option(\.run, name: .long(.literal("run")), placeholder: "address", help: .init(abstract: "The address of the workflow run, for the records."))
                Command::Command.Option(\.deadline, name: .long(.literal("deadline")), placeholder: "seconds", help: .init(abstract: "The seconds the shard may take (default: 18000)."))
                Command::Command.Option(\.image, name: .long(.literal("image")), placeholder: "name", help: .init(abstract: "The image or machine the shard runs on, for the key of each line."))
                Command::Command.Flag(
                    \.hidden,
                    name: .long(.literal("hidden")),
                    help: .init(abstract: "Run the hidden-dependency count and the hop count of each repository instead of the two checks.")
                )
                Command::Command.Positional<Self, Swift.Int>(\.shard, name: "shard", placeholder: "shard", help: .init(abstract: "The shard, counted from 1."))
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                try await check()
            } catch {
                Console.Output.error("rule codes sweep checks: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        func check() async throws(Rule::Rule.Error) {
            let started = Swift.ContinuousClock.now
            let end = started.advanced(by: .seconds(deadline))
            let work = try Rule.Application.Sweep.Part.absolute(self.work)
            let kind = hidden ? "hidden" : "checks"
            let chosen = try Rule.Application.Sweep.read("\(work)/\(kind).json")
            let shards = chosen["shards"].array ?? []
            guard shard >= 1, shard <= shards.count else { throw .configuration("\(kind).json has no shard \(shard)") }
            let names = (shards[shard - 1].array ?? []).map { Swift.String($0) }
            let heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
            let fleet = "\(work)/checkfleet"
            let logs = "\(work)/checklogs"
            let build = "\(work)/checkbuild"
            try Rule.Application.Compose.make(fleet)
            try Rule.Application.Compose.make(logs)
            let rule = rule.isEmpty ? (CommandLine.arguments.first ?? "rule") : rule
            let graph = try Rule.Application.Sweep.graph("\(work)/graph.json")
            let version = try await Rule.Application.Sweep.step(["swift", "--version"], until: end)
            let measuring = Rule.Application.Sweep.Measuring(
                graph: Dictionary(graph.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first }),
                version: version.out + version.err,
                machine: image
            )
            var pinned = Rule.Application.Sweep.Pinned(heads: heads, graph: measuring.graph, directory: "\(work)/pinned")
            let listed = try Rule.Application.Sweep.Listing.Shard(
                in: work,
                id: "\(kind)-\(shard)",
                measuring: measuring,
                kinds: hidden ? ["hidden", "hops"] : ["allocations", "validate"]
            )
            pinned.versions = listed?.listing.list.resolved
            if hidden {
                var keys: [Swift.String: Swift.String] = [:]
                for (name, key) in chosen["keys"].object ?? [] { keys[name] = Swift.String(key) }
                try await count(
                    ["hidden", "hops"],
                    names,
                    heads: heads,
                    keys: keys,
                    measuring: measuring,
                    pinned: pinned,
                    listed: listed,
                    fleet: fleet,
                    logs: logs,
                    build: "\(work)/hiddenbuild",
                    rule: rule,
                    work: work,
                    end: end
                )
                return
            }
            let platformsByName = Dictionary(graph.map { ($0.name, $0.platforms) }, uniquingKeysWith: { first, _ in first })
            let users = "\(work)/userfleet"
            let records = "\(work)/reports/unused"
            try Rule.Application.Compose.make(users)
            try Rule.Application.Compose.make(records)
            let census = census.isEmpty ? "" : try Rule.Application.Conformances.absolute(self.census)
            let unusedFile = "\(work)/unused-\(shard).jsonl"
            var unused = ""
            let allocationsFile = "\(work)/allocations-\(shard).jsonl"
            let validateFile = "\(work)/validate-\(shard).jsonl"
            var allocations = ""
            var validate = ""
            let checks = (
                allocations: Rule.Application.Sweep.Measuring.check(.allocations, [Rule.Application.Compose.platformName]),
                validate: Rule.Application.Sweep.Measuring.check(.validate, [Rule.Application.Compose.platformName])
            )
            func measured(_ name: Swift.String, _ check: Swift.String) -> Sweep::Sweep.Measurement? {
                measuring.measurement(of: name, check: check, roots: ["\(build)/allocations"], checkouts: "\(build)/allocations/.build/checkouts")
            }
            func notrun(_ name: Swift.String, _ head: Rule.Application.Sweep.Head, _ detail: Swift.String) throws(Rule::Rule.Error) {
                var lines = Rule::Rule.Sweep.Checks.notrun(name: name, owner: head.owner, sha: try head.commit(of: name), detail: detail)
                lines.allocations.measurement = measured(name, checks.allocations)
                lines.validate.measurement = measured(name, checks.validate)
                allocations += lines.allocations.json.serialize() + "\n"
                validate += lines.validate.json.serialize() + "\n"
                unused += Rule::Rule.Sweep.Unused.notrun(name: name, sha: Git.Object.ID(rawValue: head.sha), detail: detail).owned(by: head.owner).serialize() + "\n"
                try Rule.Application.Compose.write(allocations, at: allocationsFile)
                try Rule.Application.Compose.write(validate, at: validateFile)
                try Rule.Application.Compose.write(unused, at: unusedFile)
            }
            let absent = listed == nil ? [] : Rule::Rule.Counted.Scratch.measuring.filter { heads[$0] == nil }
            for name in names {
                let head = heads[name] ?? .init(sha: "")
                let sha = head.sha
                let commit = try head.commit(of: name)
                if let kept = try listed?.lines(of: name, owner: head.owner, checks: [("allocations", checks.allocations), ("validate", checks.validate)]) {
                    allocations += kept[0].reused(at: commit).serialize() + "\n"
                    validate += kept[1].reused(at: commit).serialize() + "\n"
                    try Rule.Application.Compose.write(allocations, at: allocationsFile)
                    try Rule.Application.Compose.write(validate, at: validateFile)
                    print("\(name): allocations and validate reused from \(kept[0].origin.run)")
                    continue
                }
                guard absent.isEmpty else {
                    try notrun(name, head, "the list does not hold \(absent.joined(separator: ", ")), which the count is made with")
                    continue
                }
                if Swift.ContinuousClock.now >= end {
                    try notrun(name, head, Self.late)
                    print("\(name): \(Self.late)")
                    continue
                }
                do throws(Rule::Rule.Error) {
                    try await Rule.Application.Sweep.fetch(name, at: head, into: fleet)
                } catch {
                    try Rule.Application.Compose.write("\(error)\n", at: "\(logs)/\(name).fetch.txt")
                    try notrun(name, head, "not fetched")
                    continue
                }
                let root = "\(fleet)/\(name)"
                let t0 = Swift.ContinuousClock.now
                let platforms = platformsByName[name] ?? []
                let offplatform = Rule::Rule.Sweep.Checks.offplatform(name: name, owner: head.owner, sha: commit, platforms: platforms, os: Rule.Application.Compose.platformName)
                var count = (code: 0, out: "", err: "")
                var late = false
                var unpinned: Swift.String?
                if offplatform == nil {
                    do throws(Rule::Rule.Error) {
                        try await pinned.pin(root, to: [name] + Rule::Rule.Counted.Scratch.measuring)
                        try Rule.Application.Sweep.Form.apply(to: root)
                    } catch {
                        try Rule.Application.Compose.write("\(error)\n", at: "\(logs)/\(name).fetch.txt")
                        try notrun(name, head, "a dependency could not be fetched at the sweep's head")
                        Rule.Application.Sweep.remove(root)
                        continue
                    }
                    let kept = try Rule.Application.Conformances.absolute(work)
                    let inventory = File(try Rule.Application.Compose.path("\(kept)/inventory.json")).stat.isFile
                    let ran = try await Rule.Application.Sweep.step(
                        [rule, "codes", "allocations", "--count", "--json", "--build", build, "--baselines", "\(kept)/baselines\(listed.map { "-\($0.listing.list.digest)" } ?? "")"]
                            + (inventory ? ["--inventory", "\(kept)/inventory.json"] : []),
                        in: root,
                        until: end
                    )
                    count = (ran.code, ran.out, ran.err)
                    late = late || ran.late
                    try Rule.Application.Compose.write(count.out, at: "\(logs)/\(name).allocations.jsonl")
                    try Rule.Application.Compose.write(count.err, at: "\(logs)/\(name).allocations.txt")
                    try pinned.unpin(root)
                    try Rule.Application.Sweep.Form.restore(root, to: commit)
                    unpinned = try Rule.Application.Sweep.Pinned.mismatch(
                        in: "\(build)/allocations/.build/checkouts",
                        at: heads,
                        mirrors: pinned.directory
                    )
                }
                let stated = File(try Rule.Application.Compose.path("\(work)/inventory.json")).stat.isFile
                let package = try await Rule.Application.Sweep.step(
                    [rule, "codes", "ci", "--", "package", "validate", "--repository", "\(head.owner)/\(name)", "--root", root]
                        + (stated ? ["--inventory", "\(work)/inventory.json"] : []),
                    in: root,
                    until: end
                )
                late = late || package.late
                try Rule.Application.Compose.write(package.out + package.err, at: "\(logs)/\(name).validate.txt")
                let named =
                    listed != nil
                    ? (line: Rule::Rule.Sweep.Unused.notrun(name: name, sha: commit, detail: "a sweep of a list reads no unused name"), late: false)
                    : try await self.unused(
                        name,
                        sha: sha,
                        root: root,
                        users: Rule::Rule.Sweep.Unused.dependents(of: name, in: graph),
                        heads: heads,
                        places: (fleet: users, logs: logs, build: build, records: records),
                        rule: rule,
                        census: census,
                        end: end
                    )
                if late || named.late {
                    try notrun(name, head, Self.cut)
                    print("\(name): \(Self.cut)")
                    Rule.Application.Sweep.remove(root)
                    continue
                }
                var counted =
                    offplatform ?? Rule::Rule.Sweep.Checks.allocations(name: name, owner: head.owner, sha: commit, status: count.code, output: count.out, error: count.err)
                if let unpinned {
                    counted = Rule::Rule.Sweep.Checks.notrun(name: name, owner: head.owner, sha: commit, detail: Self.unpinned + unpinned).allocations
                }
                var validated = Rule::Rule.Sweep.Checks.validate(name: name, owner: head.owner, sha: commit, status: package.code, output: package.out + package.err)
                counted.measurement = measured(name, checks.allocations)
                validated.measurement = measured(name, checks.validate)
                try listed?.keep(counted.json, as: "allocations", of: name, owner: head.owner, check: checks.allocations)
                try listed?.keep(validated.json, as: "validate", of: name, owner: head.owner, check: checks.validate)
                allocations += counted.json.serialize() + "\n"
                validate += validated.json.serialize() + "\n"
                unused += named.line.owned(by: head.owner).serialize() + "\n"
                try Rule.Application.Compose.write(allocations, at: allocationsFile)
                try Rule.Application.Compose.write(validate, at: validateFile)
                try Rule.Application.Compose.write(unused, at: unusedFile)
                let seconds = (Swift.ContinuousClock.now - t0).components.seconds
                print(
                    "\(name): allocations \(counted.check.state) (\(counted.check.detail)), validate \(validated.state), unused \(Swift.String(named.line["state"])) (\(Swift.String(named.line["detail"]))), \(seconds) s"
                )
                Rule.Application.Sweep.remove(root)
            }
            print("shard \(shard): \(names.count) repositories in \((Swift.ContinuousClock.now - started).components.seconds) s")
        }

        private func unused(
            _ name: Swift.String,
            sha: Swift.String,
            root: Swift.String,
            users: [Swift.String],
            heads: [Swift.String: Rule.Application.Sweep.Head],
            places: (fleet: Swift.String, logs: Swift.String, build: Swift.String, records: Swift.String),
            rule: Swift.String,
            census: Swift.String,
            end: Swift.ContinuousClock.Instant
        ) async throws(Rule::Rule.Error) -> (line: JSON, late: Swift.Bool) {
            let missing = await Rule.Application.Sweep.fetch(users, heads: heads, into: places.fleet)
            let found = try await Rule.Application.Sweep.step(
                [rule, "codes", "unused", "--json", "--fleet", places.fleet, "--build", places.build],
                in: root,
                until: end
            )
            if found.late { return (.null, true) }
            try Rule.Application.Compose.write(found.out, at: "\(places.logs)/\(name).unused.jsonl")
            try Rule.Application.Compose.write(
                found.err + missing.map { "not fetched: \($0.name): \($0.error)\n" }.joined(),
                at: "\(places.logs)/\(name).unused.txt"
            )
            let line = Rule::Rule.Sweep.Unused.line(name: name, sha: Git.Object.ID(rawValue: sha), status: found.code, output: found.out, error: found.err, missing: missing.count)
            if !census.isEmpty, !run.isEmpty, Swift.String(line["state"]) != "notrun" {
                let made = try await Rule.Application.Sweep.step(
                    [
                        census, "report", "--kind", "unused", "--repository", "\(heads[name]?.owner ?? Rule.organization)/\(name)", "--run", run, "--platform", "linux",
                        "--out", "\(places.records)/\(name).json", root, "\(places.logs)/\(name).unused.jsonl",
                    ],
                    in: root,
                    until: end
                )
                if made.late { return (line, true) }
                if made.code != 0 { try Rule.Application.Compose.write(made.err, at: "\(places.logs)/\(name).unused.report.txt") }
            }
            return (line, false)
        }

        private func count(
            _ kinds: [Swift.String],
            _ names: [Swift.String],
            heads: [Swift.String: Rule.Application.Sweep.Head],
            keys: [Swift.String: Swift.String],
            measuring: Rule.Application.Sweep.Measuring,
            pinned: Rule.Application.Sweep.Pinned,
            listed: Rule.Application.Sweep.Listing.Shard?,
            fleet: Swift.String,
            logs: Swift.String,
            build: Swift.String,
            rule: Swift.String,
            work: Swift.String,
            end: Swift.ContinuousClock.Instant
        ) async throws(Rule::Rule.Error) {
            var lines = Swift.Dictionary(kinds.map { ($0, "") }, uniquingKeysWith: { first, _ in first })
            func keep(_ said: JSON, _ kind: Swift.String, of name: Swift.String, reused: Swift.Bool = false) throws(Rule::Rule.Error) {
                if !reused { try listed?.keep(said, as: kind, of: name, owner: heads[name]?.owner ?? Rule.organization, check: check(kind)) }
                lines[kind, default: ""] += said.serialize() + "\n"
                try Rule.Application.Compose.write(lines[kind] ?? "", at: "\(work)/\(kind)-\(shard).jsonl")
                print("\(name): \(kind) \(Swift.String(said["state"])) (\(Swift.String(said["detail"])))")
            }
            func check(_ kind: Swift.String) -> Swift.String {
                Rule.Application.Sweep.Measuring.check(kind == "hidden" ? .hidden : .hops, [Rule.Application.Compose.platformName])
            }
            for kind in kinds { try Rule.Application.Compose.write("", at: "\(work)/\(kind)-\(shard).jsonl") }
            for name in names {
                let head = heads[name] ?? .init(sha: "")
                let commit = try head.commit(of: name)
                let root = "\(fleet)/\(name)"
                if let kept = try listed?.lines(of: name, owner: head.owner, checks: kinds.map { ($0, check($0)) }) {
                    for (kind, line) in zip(kinds, kept) { try keep(line.reused(at: commit, count: keys[name]), kind, of: name, reused: true) }
                    continue
                }
                func line(
                    _ kind: Swift.String,
                    status: Swift.Int,
                    output: Swift.String = "",
                    error: Swift.String,
                    secrets: (status: Swift.Int, output: Swift.String, error: Swift.String)? = nil
                ) -> JSON {
                    Self.line(
                        kind,
                        name: name,
                        owner: head.owner,
                        sha: commit,
                        key: keys[name] ?? "",
                        measurement: measuring.measurement(of: name, check: check(kind), roots: [root], checkouts: "\(build)/checkouts"),
                        status: status,
                        output: output,
                        error: error,
                        secrets: secrets
                    )
                }
                if Swift.ContinuousClock.now >= end {
                    for kind in kinds { try keep(line(kind, status: 2, error: Self.late), kind, of: name) }
                    continue
                }
                var unbuilt: Swift.String?
                do throws(Rule::Rule.Error) {
                    try await Rule.Application.Sweep.fetch(name, at: head, into: fleet)
                    try await pinned.pin(root, to: [name])
                    try Rule.Application.Sweep.Form.apply(to: root)
                    let built = try await Rule.Application.Sweep.step(["swift", "build", "-c", "release", "--build-path", build], in: root, until: end)
                    try Rule.Application.Compose.write(built.out + built.err, at: "\(logs)/\(name).build.txt")
                    if built.late {
                        unbuilt = Self.cut
                    } else if built.code != 0 {
                        unbuilt = "not built in release"
                    } else if let moved = try Rule.Application.Sweep.Pinned.mismatch(in: "\(build)/checkouts", at: heads, mirrors: pinned.directory) {
                        unbuilt = Self.unpinned + moved
                    }
                } catch {
                    try Rule.Application.Compose.write("\(error)\n", at: "\(logs)/\(name).fetch.txt")
                    unbuilt = "not fetched"
                }
                for kind in kinds {
                    if let unbuilt {
                        try keep(line(kind, status: 2, error: unbuilt), kind, of: name)
                        continue
                    }
                    let counted = try await Rule.Application.Sweep.step([rule, "codes", kind, "--json", "--build", build], in: root, until: end)
                    try Rule.Application.Compose.write(counted.out + counted.err, at: "\(logs)/\(name).\(kind).txt")
                    guard !counted.late else {
                        try keep(line(kind, status: 2, error: Self.cut), kind, of: name)
                        continue
                    }
                    guard kind == "hidden", counted.code == 0 else {
                        try keep(line(kind, status: counted.code, output: counted.out, error: counted.err), kind, of: name)
                        continue
                    }
                    let secrets = try await Rule.Application.Sweep.step([rule, "codes", "secrets", "--json", "--build", build], in: root, until: end)
                    try Rule.Application.Compose.write(secrets.out + secrets.err, at: "\(logs)/\(name).secrets.txt")
                    let said = line(
                        kind,
                        status: counted.code,
                        output: counted.out,
                        error: counted.err,
                        secrets: secrets.late ? (2, "", Self.cut) : (secrets.code, secrets.out, secrets.err)
                    )
                    try keep(said, kind, of: name)
                }
                Rule.Application.Sweep.remove(root)
            }
        }

        static let unpinned = "a dependency did not resolve at the sweep's head: "
        static let late = "the shard's time ran out before this repository"
        static let cut = "the shard's time ran out while this repository was checked"

        private static func line(
            _ kind: Swift.String,
            name: Swift.String,
            owner: Swift.String,
            sha: Git.Object.ID,
            key: Swift.String,
            measurement: Sweep::Sweep.Measurement?,
            status: Swift.Int,
            output: Swift.String,
            error: Swift.String,
            secrets: (status: Swift.Int, output: Swift.String, error: Swift.String)?
        ) -> JSON {
            if kind == "hidden" {
                var counted = Rule::Rule.Sweep.Checks.hidden(name: name, owner: owner, sha: sha, key: key, status: status, output: output, error: error)
                if let secrets {
                    counted = Rule::Rule.Sweep.Checks.secrets(
                        counted,
                        name: name,
                        status: secrets.status,
                        output: secrets.output,
                        error: secrets.error
                    )
                }
                counted.check.measurement = measurement
                return counted.json
            }
            var counted = Rule::Rule.Sweep.Checks.hops(name: name, owner: owner, sha: sha, key: key, status: status, output: output, error: error)
            counted.check.measurement = measurement
            return counted.json
        }
    }
#endif
