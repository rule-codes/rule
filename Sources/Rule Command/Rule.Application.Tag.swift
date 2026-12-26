#if Command
    import Async_Fanout
    package import Command
    import Console
    import File_System
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Composition

    extension Rule.Application {
        @Memberwise
        package struct Tag: Sendable, Command::Command.`Protocol` {
            package var repositories: [Swift.String] = []
            package var version: Swift.String = ""
            package var into: Swift.String = "tag"
            package var ready: Swift.String = ""
            package var closed: Swift.Bool = false
            package var timeout: Swift.Int?
            package var sweep: Swift.Bool = false
            package var checks: Swift.String = ""
            package var catalogue: Swift.String = ""
        }
    }

    extension Rule.Application.Tag {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "tag",
                abstract: "Pin the heads of a set of repositories, check them together once, and say which closed rows may be tagged.",
                discussion: """
                    Each argument is the name of a repository in rule-codes, alone or with its version \
                    (pair@0.1.1); one without a version gets --version. Together they are the set, the packages of \
                    this release, and each is a row. A package gets its tag only when everything it takes from \
                    rule-codes is released, and its manifest at the tag names, for each of them, the version it has \
                    in this release, and otherwise its newest released version. The command reads each row's head of \
                    main, and the tag's commit where the repository has the tag already; a version before the \
                    newest released one is refused. A repository of rule-codes that a row takes from its address, at \
                    any depth, and that the set does not name is pinned too: at the tag of its newest released \
                    version when it has one, else at its head. The snapshot, one commit for each repository, goes to \
                    <directory>/snapshot.json ([{"name", "sha", "role", "version"}], the role being row, released or \
                    outside; one outside has no version), with the packages the allocation count is made with (outside) and each \
                    package from outside the fleet (role package) at the version the snapshot resolves with; rule codes sweep \
                    list gives that file to the sweeps. A version that breaks the newest released one (another \
                    middle number below 1.0.0, another first number after) is released together with everything that \
                    takes the package: a row may not be tagged while a package of rule-codes that takes it, by \
                    census's catalogue, is not in the set, and the command names each; a package of another \
                    organization that takes it is named on a line of its own and holds nothing. \
                    A row is closed when every repository of rule-codes it takes, at any depth, is released \
                    or is a closed row of this run; the command prints the closed rows, and for each open row every \
                    repository that keeps it open. For each row it writes the manifests its tag gets to \
                    <directory>/manifests/<name>: in each .package(…) that names a repository of rule-codes, \
                    branch: "…" becomes its version (.upToNextMinor(from:) below 1.0.0, from: after), and SwiftPM \
                    must read the result with no branch or revision left for rule-codes; a dependency without any version \
                    is named and holds the row. With --closed the command \
                    stops there. Otherwise it fetches the snapshot's commits into <directory>/fleet and checks them \
                    together once: one composition, in <directory>/composition, is built and each row's tests run, \
                    as rule codes compose --test does; a repository that is no row is built without its tests. Each \
                    row's commit must also be ready by census's own count (lint, platform checks, validate, \
                    allocations), read from rule.codes or from --ready: census must have read that commit and found \
                    nothing missing, with an excepted item counting as census counts it. The command prints one line \
                    for each repository: its commit, whether it is closed, and whether it may be tagged, with every \
                    reason when it may not. A row may be tagged when it is closed, nothing is missing, and every row \
                    it takes may be tagged too: a row that may not stops only the rows that take it. Main may move \
                    on meanwhile: the verdicts are of the snapshot's commits. The command makes no tag and changes \
                    nothing outside <directory>. The exit status is 0 when every row may be tagged or has the tag \
                    already (with --closed: is closed), 1 when one row may not, 2 when the command could not do its \
                    work. With --sweep the command judges a repository's first tag by snapshot: it takes one \
                    repository, and the set is that package and every package of rule-codes it depends on, at any \
                    depth, each a row at the commit of main that its latest linux sweep built, read from census's \
                    checks (\(Swept.location), or --checks), and one that was never released gets --version. Nothing is built: a row may be tagged when that sweep \
                    was green, its allocation check is green or excepted at that same commit, its manifests take the \
                    versions, and every row it takes may be tagged too. It prints the snapshot and the verdicts.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.version,
                    name: .long(.literal("version")),
                    placeholder: "version",
                    help: .init(abstract: "The version of each repository that states none, such as 0.1.0.")
                )
                Command::Command.Option(
                    \.into,
                    name: .long(.literal("into")),
                    placeholder: "directory",
                    help: .init(abstract: "The directory the snapshot, the checkouts and the composition go into (default: tag).")
                )
                Command::Command.Option(
                    \.ready,
                    name: .long(.literal("ready")),
                    placeholder: "file",
                    help: .init(abstract: "A local copy of census's readiness (default: fetched from \(Readiness.location)).")
                )
                Command::Command.Flag(
                    \.closed,
                    name: .long(.literal("closed")),
                    help: .init(abstract: "Say which rows are closed, write the manifests, and stop: nothing is built.")
                )
                Command::Command.Flag(
                    \.sweep,
                    name: .long(.literal("sweep")),
                    help: .init(abstract: "Snapshot one package and all it depends on at the commits the latest sweep built; nothing is built.")
                )
                Command::Command.Option(
                    \.checks,
                    name: .long(.literal("checks")),
                    placeholder: "file",
                    help: .init(abstract: "A local copy of census's checks, for --sweep (default: fetched from \(Swept.location)).")
                )
                Command::Command.Option(
                    \.catalogue,
                    name: .long(.literal("catalogue")),
                    placeholder: "file",
                    help: .init(abstract: "A local copy of census's catalogue, for a breaking version (default: fetched from \(Rule.Inventory.catalogue)).")
                )
                Command::Command.Option(
                    \.timeout,
                    name: .long(.literal("test-timeout")),
                    placeholder: "seconds",
                    help: .init(abstract: "The time one repository's tests may take (default: 1800).")
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.repositories,
                    name: "repositories",
                    placeholder: "repository",
                    arity: .atLeast(1),
                    help: .init(abstract: "The name of a repository in rule-codes, alone or as name@version.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                code = try await (sweep ? swept() : tag())
            } catch {
                Console.Output.error("rule codes tag: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }

        private func tag() async throws(Rule::Rule.Error) -> Swift.Int32 {
            let release = try Release(repositories, version: version)
            let root = try Self.root(into)
            let read = try await read(release, beneath: .outside, in: root)
            guard !closed else {
                let table = Table(snapshot: read.snapshot, takes: read.takes, reasons: read.reasons)
                for line in table.lines { print(line) }
                return table.wanted.allSatisfy(\.closed) ? 0 : 1
            }

            let directory = "\(root)/composition"
            try Rule.Application.Compose.make(directory)
            let compose = Rule.Application.Compose(into: directory, test: true, timeout: timeout)
            let results = try await compose.test(read.members, in: File.Directory(try Rule.Application.Compose.path(directory)))
            try Rule.Application.Compose.record(results, in: File.Directory(try Rule.Application.Compose.path(directory))) { _ in false }

            let readiness = try Readiness(
                try await Rule.Inventory.text(ready, from: Readiness.location, as: "census's readiness", option: "--ready")
            )
            let table = Table(
                snapshot: read.snapshot,
                takes: read.takes,
                reasons: Table.reasons(of: read.snapshot, results: results, readiness: readiness, manifests: read.reasons)
            )
            for line in table.lines { print(line) }
            print("no tag was made")
            return table.wanted.allSatisfy(\.may) ? 0 : 1
        }
    }

    extension Rule.Application.Tag {
        static func names(_ repositories: [Swift.String]) throws(Rule::Rule.Error) -> [Swift.String] {
            var names: [Swift.String] = []
            for repository in repositories {
                guard !repository.isEmpty, !repository.contains("/"), !repository.hasPrefix(".") else {
                    throw .configuration("\(repository) is not the name of a repository in \(Rule.organization)")
                }
                guard !names.contains(repository) else { throw .configuration("the set names \(repository) twice") }
                names.append(repository)
            }
            return names
        }

        static func root(_ text: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
            try Rule.Application.Compose.make(text)
            let stated = try Rule.Application.Compose.path(text)
            do throws(File.System.Canonical.Error) {
                return "\(try File.System.Canonical.resolve(stated))"
            } catch {
                throw .filesystem("cannot resolve \(text): \(error)")
            }
        }

        static func members(
            _ pins: [Pin],
            in fleet: Swift.String
        ) async throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Member] {
            let heads = Swift.Dictionary(pins.map { ($0.name, Rule.Application.Sweep.Head(sha: $0.sha)) }, uniquingKeysWith: { first, _ in first })
            let failed = await Rule.Application.Sweep.fetch(pins.map(\.name), heads: heads, into: fleet)
            if let failure = failed.first { throw .repository("\(failure.name): \(failure.error)") }
            let read: [Swift.Result<Rule::Rule.Composition.Member, Rule::Rule.Error>] = await Async.Fanout().map(pins) { pin in
                do throws(Rule::Rule.Error) {
                    return .success(
                        try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                            var member = try Rule::Rule.Composition.Member(
                                checkout: File.Directory(try Rule.Application.Compose.path("\(fleet)/\(pin.name)"))
                            )
                            member.tested = pin.role == .row
                            return member
                        }
                    )
                } catch {
                    return .failure(error)
                }
            }
            var members: [Rule::Rule.Composition.Member] = []
            for result in read {
                switch result {
                case .success(let member): members.append(member)
                case .failure(let error): throw error
                }
            }
            return members
        }
    }
#endif
