#if Command
    package import Command
    import Console
    import Environment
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
        // UNFROZEN: the command will gain options.
        @Memberwise
        package struct Reports: Sendable, Command::Command.`Protocol` {
            package var shard: Swift.Int = 1
            package var work: Swift.String = "work"
            package var rule: Swift.String = ""
            package var census: Swift.String = ""
            package var run: Swift.String = ""
            package var deadline: Swift.Int = 18000
            package var container: Swift.String = ""
            package var tests: Swift.String = ""
            package var seccomp: Swift.String = ""
            package var image: Swift.String = ""
        }
    }

    extension Rule.Application.Sweep.Reports {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "reports",
                abstract: "Run the checks interface, readme, coverage, laws and conformances of the repositories of one shard at the sweep's heads.",
                discussion: """
                    The work directory holds checks.json ({"shards": [[names]]}, which `rule codes sweep choose \
                    --checks` writes) and heads.json (rule-codes/Issues#134). Each repository of the shard is fetched \
                    into <work>/reportfleet, its dependencies are taken at their commits of heads.json (fetched into \
                    <work>/reportpinned and given to SwiftPM as mirrors), and five commands run in it, each for at most 30 minutes: census \
                    interface with --census, rule codes readme --check --json against the interface census just read \
                    (against the record rule.codes holds where it could not be read), rule codes coverage --json, \
                    rule codes laws --built --json on the record coverage made, and \
                    rule codes conformances --json, the last three with one build directory for the shard at \
                    <work>/reportbuild. It writes one line for each repository to \
                    <work>/interface-<shard>.jsonl, <work>/readme-<shard>.jsonl, <work>/coverage-<shard>.jsonl, \
                    <work>/laws-<shard>.jsonl and <work>/conformances-<shard>.jsonl, \
                    in the shape census record reads, each with the key of what it was measured on (none without a \
                    graph.json that names the repository), and each command's output to <work>/reportlogs. A README that is not \
                    the generated one, and holds no text of a person that the generator would lose, is made anew as \
                    <work>/readmes/<name>.md, which `rule codes sweep readmes` commits to its repository. With --census and \
                    --run, it also writes what census post sends: the interface to <work>/reports/interface/<name>.json \
                    and, with census report, the coverage and conformance records to <work>/reports/coverage and \
                    <work>/reports/conformances. A repository with a version tag census does not hold yet, by the readiness on \
                    rule.codes, is also read at its latest one, into <work>/reports/interface/<name>.tag.json: census \
                    compares each later head with it. A tag that could not be read is named in the output and read \
                    again by the next sweep. With --tests, the repositories it names and those below them in \
                    <work>/graph.json also get rule codes test --required --json, on the build coverage made (none when \
                    the coverage is notrun), and with --census and --run its record in <work>/reports/tests; it changes \
                    no line and no exit status. A repository it reaches after --deadline seconds is notrun. With --container, the shard runs in that Docker \
                    image (with the libraries the checks build against) at the same paths, and what it writes belongs to the \
                    user that runs the command; when a POSTGRES_HOST, _PORT, _USER, _PASSWORD or _DB variable is set, the \
                    container gets it and the host's network, so the tests reach that server. With --seccomp, the container has that \
                    profile, as the parts of a sweep have it, so that the io_uring tests run and coverage counts what they \
                    run. The exit \
                    status is 0 when the lines are written, 2 when the work directory could not be read.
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
                    help: .init(abstract: "The census program that reads the interface and writes the records; without it the interface is notrun.")
                )
                Command::Command.Option(\.run, name: .long(.literal("run")), placeholder: "address", help: .init(abstract: "The address of the workflow run, for the records."))
                Command::Command.Option(\.deadline, name: .long(.literal("deadline")), placeholder: "seconds", help: .init(abstract: "The seconds the shard may take (default: 18000)."))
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
                Command::Command.Option(
                    \.image,
                    name: .long(.literal("image")),
                    placeholder: "name",
                    help: .init(abstract: "The image or machine the shard runs on, for the key of each line (default: with --container, its image by digest).")
                )
                Command::Command.Option(
                    \.tests,
                    name: .long(.literal("tests")),
                    placeholder: "names",
                    help: .init(abstract: "Count the tests of these repositories (separated by spaces) and of those below them.")
                )
                Command::Command.Positional<Self, Swift.Int>(\.shard, name: "shard", placeholder: "shard", help: .init(abstract: "The shard, counted from 1."))
            }
        }

        package func contained(environment: [Swift.String]) -> Rule.Application.Sweep.Container {
            .init(
                image: container,
                seccomp: seccomp,
                packages: Rule.Application.Sweep.Container.reports,
                environment: environment
            )
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                if !container.isEmpty {
                    let container = contained(environment: Rule.Application.Sweep.Container.passed { Environment.read($0) != nil })
                    Process.Exit.normal(try await container.run(CommandLine.arguments))
                }
                try await report()
            } catch {
                Console.Output.error("rule codes sweep reports: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        private func report() async throws(Rule::Rule.Error) {
            let work = try Rule.Application.Sweep.Part.absolute(self.work)
            let shards = try Rule.Application.Sweep.read("\(work)/checks.json")["shards"].array ?? []
            guard shard >= 1, shard <= shards.count else { throw .configuration("checks.json has no shard \(shard)") }
            let names = (shards[shard - 1].array ?? []).map { Swift.String($0) }
            let heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
            let fleet = "\(work)/reportfleet"
            let logs = "\(work)/reportlogs"
            let build = "\(work)/reportbuild"
            let records = "\(work)/reports"
            let readmes = "\(work)/readmes"
            for folder in [fleet, logs, readmes, "\(records)/interface", "\(records)/coverage", "\(records)/conformances"] {
                try Rule.Application.Compose.make(folder)
            }
            let rule = rule.isEmpty ? (CommandLine.arguments.first ?? "rule") : rule
            let census = census.isEmpty ? "" : try Rule.Application.Conformances.absolute(self.census)
            let files = (
                interface: "\(work)/interface-\(shard).jsonl",
                readme: "\(work)/readme-\(shard).jsonl",
                coverage: "\(work)/coverage-\(shard).jsonl",
                laws: "\(work)/laws-\(shard).jsonl",
                conformances: "\(work)/conformances-\(shard).jsonl"
            )
            var written = (interface: "", readme: "", coverage: "", laws: "", conformances: "")
            let counted = Self.counted(tests, work: work)
            if !counted.isEmpty { try Rule.Application.Compose.make("\(records)/tests") }
            var graph: [Rule::Rule.Composition.Plan.Node] = []
            do throws(Rule::Rule.Error) {
                graph = try Rule.Application.Sweep.graph("\(work)/graph.json")
            } catch {
                Console.Output.error("rule codes sweep reports: nothing beneath a package is pinned: \(error)\n")
            }
            var pinned = Rule.Application.Sweep.Pinned(
                heads: heads,
                graph: Dictionary(graph.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first }),
                directory: "\(work)/reportpinned"
            )
            let listing = try Rule.Application.Sweep.Listing(in: work)
            pinned.versions = listing?.list.resolved
            let tags = census.isEmpty || run.isEmpty || listing != nil ? [:] : await Self.held()
            let started = Swift.ContinuousClock.now
            let end = started.advanced(by: .seconds(deadline))
            let version = try await Rule.Application.Sweep.step(["swift", "--version"], until: end)
            let measuring = Rule.Application.Sweep.Measuring(graph: pinned.graph, version: version.out + version.err, machine: image)
            let checks = Self.methods.map { (kind: "\($0)", check: Rule.Application.Sweep.Measuring.check($0, [Rule.Application.Compose.platformName])) }
            let listed = try Rule.Application.Sweep.Listing.Shard(in: work, id: "reports-\(shard)", measuring: measuring, kinds: checks.map(\.kind))
            for name in names {
                let head = heads[name] ?? .init(sha: "")
                let commit = try head.commit(of: name)
                let lines: Lines
                if let kept = try listed?.lines(of: name, owner: head.owner, checks: checks) {
                    lines = try Self.lines(kept.map { $0.reused(at: commit) })
                } else if Swift.ContinuousClock.now >= end {
                    lines = Self.notrun(name, owner: head.owner, sha: commit, detail: Rule.Application.Sweep.Checks.late, measuring: measuring)
                } else {
                    lines = try await measure(
                        name,
                        head: head,
                        counting: counted.contains(name),
                        rule: rule,
                        census: census,
                        fleet: fleet,
                        pinned: pinned,
                        measuring: measuring,
                        logs: logs,
                        build: build,
                        records: records,
                        readmes: readmes
                    )
                    for (each, line) in zip(checks, Self.json(lines)) { try listed?.keep(line, as: each.kind, of: name, owner: head.owner, check: each.check) }
                    if !census.isEmpty, !run.isEmpty, listed == nil {
                        do throws(Rule::Rule.Error) {
                            try await tagged(name, owner: head.owner, held: tags["\(head.owner)/\(name)".lowercased()], census: census, fleet: fleet, logs: logs, records: records)
                        } catch {
                            print("\(name): the interface at its version tag is not read: \(error)")
                        }
                    }
                }
                written.interface += lines.interface.json.serialize() + "\n"
                written.readme += lines.readme.json.serialize() + "\n"
                written.coverage += lines.coverage.json.serialize() + "\n"
                written.laws += lines.laws.json.serialize() + "\n"
                written.conformances += lines.conformances.json.serialize() + "\n"
                try Rule.Application.Compose.write(written.interface, at: files.interface)
                try Rule.Application.Compose.write(written.readme, at: files.readme)
                try Rule.Application.Compose.write(written.coverage, at: files.coverage)
                try Rule.Application.Compose.write(written.laws, at: files.laws)
                try Rule.Application.Compose.write(written.conformances, at: files.conformances)
                print(
                    "\(name): interface \(lines.interface.state), readme \(lines.readme.check.state), coverage \(lines.coverage.state) (\(lines.coverage.detail)), laws \(lines.laws.state) (\(lines.laws.detail)), conformances \(lines.conformances.state) (\(lines.conformances.detail))"
                )
            }
            print("shard \(shard): \(names.count) repositories in \((Swift.ContinuousClock.now - started).components.seconds) s")
        }

        private func measure(
            _ name: Swift.String,
            head: Rule.Application.Sweep.Head,
            counting: Swift.Bool,
            rule: Swift.String,
            census: Swift.String,
            fleet: Swift.String,
            pinned: Rule.Application.Sweep.Pinned,
            measuring: Rule.Application.Sweep.Measuring,
            logs: Swift.String,
            build: Swift.String,
            records: Swift.String,
            readmes: Swift.String
        ) async throws(Rule::Rule.Error) -> Lines {
            let commit = try head.commit(of: name)
            let root = "\(fleet)/\(name)"
            defer { Rule.Application.Sweep.remove(root) }
            var missed = "not fetched"
            do throws(Rule::Rule.Error) {
                try await Rule.Application.Sweep.fetch(name, at: head, into: fleet)
                missed = "a dependency could not be fetched at the sweep's head"
                try await pinned.pin(root, to: [name])
            } catch {
                try Rule.Application.Compose.write("\(error)\n", at: "\(logs)/\(name).fetch.txt")
                return Self.notrun(name, owner: head.owner, sha: commit, detail: missed, measuring: measuring)
            }
            let repository = "\(head.owner)/\(name)"
            var interface: Sweep::Sweep.Check
            let record = "\(records)/interface/\(name).json"
            if census.isEmpty {
                interface = Rule::Rule.Sweep.Reports.notrun(name: name, owner: head.owner, sha: commit, detail: "no census program was given")
            } else {
                let read = try await Self.run(
                    [census, "interface", "--repository", repository, "--run", run, "--platform", "linux", "--out", record, root],
                    in: root
                )
                try Rule.Application.Compose.write(read.err, at: "\(logs)/\(name).interface.txt")
                interface = Rule::Rule.Sweep.Reports.interface(name: name, owner: head.owner, sha: commit, status: read.code, error: read.err)
            }
            let checked = try await Self.run(
                Rule::Rule.Sweep.Reports.readme(rule: rule, repository: .init(owner: head.owner, name: name), interface: interface.state == .green ? record : nil),
                in: root
            )
            try Rule.Application.Compose.write(checked.out + checked.err, at: "\(logs)/\(name).readme.txt")
            var readme = Rule::Rule.Sweep.Checks.readme(name: name, owner: head.owner, sha: commit, status: checked.code, output: checked.out, error: checked.err)
            readme = Rule::Rule.Sweep.Reports.readme(readme, read: interface.state)
            if Rule::Rule.Sweep.Reports.writes(readme, output: checked.out) {
                let written = try await Self.run(
                    Rule::Rule.Sweep.Reports.readme(rule: rule, repository: .init(owner: head.owner, name: name), interface: record, checking: false),
                    in: root
                )
                if written.code == 0, !written.out.isEmpty {
                    try Rule.Application.Compose.write(written.out, at: "\(readmes)/\(name).md")
                }
            }
            interface.measurement = Self.measurement(.interface, of: name, by: measuring, roots: [root], checkouts: "\(root)/.build/checkouts")
            readme.check.measurement = Self.measurement(.readme, of: name, by: measuring, roots: [root], checkouts: "\(root)/.build/checkouts")
            do throws(Rule::Rule.Error) {
                try Rule.Application.Sweep.Form.apply(to: root)
            } catch {
                try Rule.Application.Compose.write("\(error)\n", at: "\(logs)/\(name).fetch.txt")
                let unmeasured = Self.notrun(name, owner: head.owner, sha: commit, detail: "no release form", measuring: measuring)
                return (interface, readme, unmeasured.coverage, unmeasured.laws, unmeasured.conformances)
            }
            let covered = try await Self.run([rule, "codes", "coverage", "--json", "--build", build], in: root)
            try Rule.Application.Compose.write(covered.out, at: "\(logs)/\(name).coverage.jsonl")
            try Rule.Application.Compose.write(covered.err, at: "\(logs)/\(name).coverage.txt")
            let judged = try await Self.run([rule, "codes", "laws", "--json", "--built", "--build", build], in: root)
            try Rule.Application.Compose.write(judged.out, at: "\(logs)/\(name).laws.jsonl")
            try Rule.Application.Compose.write(judged.err, at: "\(logs)/\(name).laws.txt")
            let probe = "\(build)/conformances/probe"
            Rule.Application.Sweep.remove("\(probe)/Package.resolved")
            let conformed = try await Self.run([rule, "codes", "conformances", "--json", "--build", build], in: root)
            try Rule.Application.Compose.write(conformed.out, at: "\(logs)/\(name).conformances.jsonl")
            try Rule.Application.Compose.write(conformed.err, at: "\(logs)/\(name).conformances.txt")
            var coverage = Rule::Rule.Sweep.Reports.coverage(name: name, owner: head.owner, sha: commit, status: covered.code, output: covered.out, error: covered.err)
            var conformances = Rule::Rule.Sweep.Reports.conformances(name: name, owner: head.owner, sha: commit, status: conformed.code, output: conformed.out, error: conformed.err)
            coverage.measurement = Self.measurement(.coverage, of: name, by: measuring, roots: [root, "\(root)/Tests"], checkouts: "\(build)/checkouts")
            var laws = Rule::Rule.Sweep.Reports.laws(
                name: name,
                owner: head.owner,
                sha: commit,
                status: judged.code,
                output: judged.out,
                error: judged.err,
                passed: Rule::Rule.Sweep.Reports.passed(covered.out, status: covered.code)
            )
            laws.measurement = Self.measurement(.laws, of: name, by: measuring, roots: [root, "\(root)/Tests"], checkouts: "\(build)/checkouts")
            let probed = File(try Rule.Application.Compose.path("\(probe)/Package.resolved")).stat.isFile
            conformances.measurement = Self.measurement(
                .conformances,
                of: name,
                by: measuring,
                roots: [probed ? probe : root],
                checkouts: probed ? "\(probe)/.build/checkouts" : "\(build)/checkouts"
            )
            if !census.isEmpty, !run.isEmpty {
                for (kind, line) in [("coverage", coverage), ("conformances", conformances)] where line.state != .notrun {
                    let made = try await Self.run(
                        [
                            census, "report", "--kind", kind, "--repository", repository, "--run", run, "--platform", "linux",
                            "--out", "\(records)/\(kind)/\(name).json", root, "\(logs)/\(name).\(kind).jsonl",
                        ],
                        in: root
                    )
                    if made.code != 0 { try Rule.Application.Compose.write(made.err, at: "\(logs)/\(name).\(kind).report.txt") }
                }
            }
            if counting, coverage.state != .notrun {
                do throws(Rule::Rule.Error) {
                    try await count(name, repository: repository, root: root, rule: rule, census: census, logs: logs, build: build, records: records)
                } catch {
                    print("\(name): tests not counted: \(error)")
                }
            }
            return (interface, readme, coverage, laws, conformances)
        }

        typealias Lines = (interface: Sweep::Sweep.Check, readme: Sweep::Sweep.Readme, coverage: Sweep::Sweep.Check, laws: Sweep::Sweep.Check, conformances: Sweep::Sweep.Check)

        static let methods: [Rule::Rule.Sweep.Method] = [.interface, .readme, .coverage, .laws, .conformances]

        static func json(_ lines: Lines) -> [JSON] {
            [lines.interface.json, lines.readme.json, lines.coverage.json, lines.laws.json, lines.conformances.json]
        }

        static func lines(_ kept: [JSON]) throws(Rule::Rule.Error) -> Lines {
            do throws(JSON.Error) {
                return (
                    try .init(json: kept[0]), try .init(json: kept[1]), try .init(json: kept[2]), try .init(json: kept[3]), try .init(json: kept[4])
                )
            } catch {
                throw .configuration("a kept report cannot be read: \(error)")
            }
        }

        private static func measurement(
            _ method: Rule::Rule.Sweep.Method,
            of name: Swift.String,
            by measuring: Rule.Application.Sweep.Measuring,
            roots: [Swift.String] = [],
            checkouts: Swift.String = ""
        ) -> Sweep::Sweep.Measurement? {
            let check = Rule.Application.Sweep.Measuring.check(method, [Rule.Application.Compose.platformName])
            return measuring.measurement(of: name, check: check, roots: roots, checkouts: checkouts)
        }

        private static func notrun(
            _ name: Swift.String,
            owner: Swift.String,
            sha: Git.Object.ID,
            detail: Swift.String,
            measuring: Rule.Application.Sweep.Measuring
        ) -> Lines {
            func line(_ method: Rule::Rule.Sweep.Method) -> Sweep::Sweep.Check {
                var line = Rule::Rule.Sweep.Reports.notrun(name: name, owner: owner, sha: sha, detail: detail)
                line.measurement = measurement(method, of: name, by: measuring)
                return line
            }
            return (line(.interface), .init(check: line(.readme)), line(.coverage), line(.laws), line(.conformances))
        }

        private static func held() async -> [Swift.String: Rule::Rule.Sweep.Tag] {
            do throws(Rule::Rule.Error) {
                return Rule::Rule.Sweep.Tag.held(
                    in: try await Rule::Rule.Inventory.text("", from: Rule.Application.Tag.Readiness.location, as: "census's readiness", option: "--census")
                )
            } catch {
                Console.Output.error("rule codes sweep reports: every version tag is read again: \(error)\n")
                return [:]
            }
        }

        private func tagged(
            _ name: Swift.String,
            owner: Swift.String,
            held: Rule::Rule.Sweep.Tag?,
            census: Swift.String,
            fleet: Swift.String,
            logs: Swift.String,
            records: Swift.String
        ) async throws(Rule::Rule.Error) {
            let listed = try await Self.run(["git", "ls-remote", "--tags", "https://github.com/\(owner)/\(name)"], in: fleet)
            guard listed.code == 0 else { throw .repository("its tags could not be listed: \(listed.err)") }
            guard let tag = Rule::Rule.Sweep.Tag.latest(in: listed.out), tag != held else { return }
            let tags = "\(fleet)/tags"
            try Rule.Application.Compose.make(tags)
            try await Rule.Application.Sweep.fetch(name, at: .init(sha: tag.head.description, owner: owner), into: tags)
            let root = "\(tags)/\(name)"
            defer { Rule.Application.Sweep.remove(root) }
            let read = try await Self.run(
                [
                    census, "interface", "--repository", "\(owner)/\(name)", "--run", run, "--platform", "linux", "--tag", tag.name,
                    "--out", "\(records)/interface/\(name).tag.json", root,
                ],
                in: root
            )
            try Rule.Application.Compose.write(read.err, at: "\(logs)/\(name).tag.txt")
            guard read.code == 0 else { throw .process("census interface ended with \(read.code) at the tag \(tag.name)") }
            print("\(name): the interface at the tag \(tag.name) is read")
        }

        private static func counted(_ tests: Swift.String, work: Swift.String) -> Swift.Set<Swift.String> {
            let names = tests.split(separator: " ").map(Swift.String.init)
            guard !names.isEmpty else { return [] }
            do throws(Rule::Rule.Error) {
                return Rule::Rule.Sweep.Reports.tested(names, in: try Rule.Application.Sweep.graph("\(work)/graph.json"))
            } catch {
                Console.Output.error("rule codes sweep reports: no tests are counted: \(error)\n")
                return []
            }
        }

        private func count(
            _ name: Swift.String,
            repository: Swift.String,
            root: Swift.String,
            rule: Swift.String,
            census: Swift.String,
            logs: Swift.String,
            build: Swift.String,
            records: Swift.String
        ) async throws(Rule::Rule.Error) {
            let started = Swift.ContinuousClock.now
            let counted = try await Self.run([rule, "codes", "test", "--required", "--json", "--built", build], in: root)
            try Rule.Application.Compose.write(counted.out, at: "\(logs)/\(name).tests.jsonl")
            try Rule.Application.Compose.write(counted.err, at: "\(logs)/\(name).tests.txt")
            print("\(name): tests counted in \((Swift.ContinuousClock.now - started).components.seconds) s, exit \(counted.code)")
            guard !census.isEmpty, !run.isEmpty, !counted.out.isEmpty else { return }
            let made = try await Self.run(
                [
                    census, "report", "--kind", "tests", "--repository", repository, "--run", run, "--platform", "linux",
                    "--out", "\(records)/tests/\(name).json", root, "\(logs)/\(name).tests.jsonl",
                ],
                in: root
            )
            if made.code != 0 { try Rule.Application.Compose.write(made.err, at: "\(logs)/\(name).tests.report.txt") }
        }

        static func run(
            _ program: [Swift.String],
            in directory: Swift.String
        ) async throws(Rule::Rule.Error) -> (code: Swift.Int, out: Swift.String, err: Swift.String) {
            let path = try Rule.Application.Compose.path(directory)
            return try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                let output: Process.Output
                do throws(Process.Error) {
                    output = try Process.Spawn.run(
                        .init(
                            executable: Package.Manager.launcher,
                            arguments: program,
                            stdout: .pipe,
                            stderr: .pipe,
                            directory: path,
                            timeout: .seconds(1800)
                        )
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
