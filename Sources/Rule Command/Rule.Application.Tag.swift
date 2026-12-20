import Async_Fanout
package import Command
import Console
import File_System
import Git
import JSON
import Process
package import Rule
import Rule_Composition

extension Rule.Application {
    package struct Tag: Sendable, Command::Command.`Protocol` {
        package var repositories: [Swift.String]
        package var version: Swift.String
        package var into: Swift.String
        package var ready: Swift.String
        package var push: Swift.Bool
        package var closed: Swift.Bool
        package var timeout: Swift.Int?
        package var sweep: Swift.Bool
        package var checks: Swift.String

        package init(
            repositories: [Swift.String] = [],
            version: Swift.String = "",
            into: Swift.String = "tag",
            ready: Swift.String = "",
            push: Swift.Bool = false,
            closed: Swift.Bool = false,
            timeout: Swift.Int? = nil,
            sweep: Swift.Bool = false,
            checks: Swift.String = ""
        ) {
            self.repositories = repositories
            self.version = version
            self.into = into
            self.ready = ready
            self.push = push
            self.closed = closed
            self.timeout = timeout
            self.sweep = sweep
            self.checks = checks
        }
    }
}

extension Rule.Application.Tag {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "tag",
            abstract: "Pin the heads of a set of repositories, check them together once, and tag the closed rows that are ready.",
            discussion: """
                Each argument is the name of a repository in rule-codes; together they are the set, and each is a \
                row. A package gets the tag <version> only when everything it takes from rule-codes has that tag, \
                and its manifest at the tag names those versions. The command reads each row's head of main, and \
                the tag's commit where the repository has the tag already. A repository of rule-codes that a row \
                takes from its address, at any depth, and that the set does not name is pinned too: at its tag \
                when it has one, else at its head. The snapshot, one commit for each repository, goes to \
                <directory>/snapshot.json ([{"name", "sha", "role"}], the role being row, released or outside). \
                A row is closed when every repository of rule-codes it takes, at any depth, has the tag already \
                or is a closed row of this run; the command prints the closed rows, and for each open row every \
                repository that keeps it open. For each row it writes the manifests its tag gets to \
                <directory>/manifests/<name>: in each .package(…) that names a repository of rule-codes, \
                branch: "…" becomes the version (.upToNextMinor(from:) below 1.0.0, from: after), and SwiftPM \
                must read the result with no branch or revision left for rule-codes. With --closed the command \
                stops there. Otherwise it fetches the snapshot's commits into <directory>/fleet and checks them \
                together once: one composition, in <directory>/composition, is built and each row's tests run, \
                as rule codes compose --test does; a repository that is no row is built without its tests. Each \
                row's commit must also be ready by census's own count (lint, platform checks, validate, \
                allocations), read from rule.codes or from --ready: census must have read that commit and found \
                nothing missing, with an excepted item counting as census counts it. The command prints one line \
                for each repository: its commit, whether it is closed, and whether it may be tagged, with every \
                reason when it may not. A row may be tagged when it is closed, nothing is missing, and every row \
                it takes may be tagged too: a row that may not stops only the rows that take it. Main may move \
                on meanwhile: the verdicts and the tags are of the snapshot's commits. Without --push the \
                command changes nothing outside <directory>. With --push it tags each row that may be tagged, \
                the rows that take no other row first: where the manifests changed it commits them on the row's \
                commit and pushes that new commit as the tag <version>, so the tag is one commit past main and \
                main keeps following main; where no manifest changed it pushes the row's commit itself. The exit \
                status is 0 when every row may be tagged or has the tag already (with --closed: is closed; with \
                --push: and every tag was pushed), 1 when one row may not, 2 when the command could not do its \
                work. With --sweep the command makes a repository's first tag by snapshot: it takes one repository, \
                and the set is that package and every package of rule-codes it depends on, at any depth, each a \
                row at the commit of main that its latest linux sweep built, read from census's checks \
                (\(Swept.location), or --checks). Nothing is built: a row may be tagged when that sweep was green, \
                its allocation check is green or excepted at that same commit, its manifests take the versions, and \
                every row it takes may be tagged too. Without --push this is a dry run: it prints the snapshot and \
                makes no tag.
                """
        )
    }

    package static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.version,
                name: .long(.literal("version")),
                placeholder: "version",
                help: .init(abstract: "The tag's name, such as 0.1.0.")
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
                \.push,
                name: .long(.literal("push")),
                help: .init(abstract: "Make the tag of each row that may be tagged, and push it.")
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
                help: .init(abstract: "The name of a repository in rule-codes.")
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
        let reference = try Self.reference(version)
        let release = try Release(version)
        let names = try Self.names(repositories)
        guard !(closed && push) else { throw .configuration("--closed builds nothing, so it cannot go with --push") }
        let root = try Self.root(into)
        let fleet = "\(root)/fleet"
        Rule.Application.Sweep.remove(fleet)
        try Rule.Application.Compose.make(fleet)

        var snapshot = zip(names, try await Self.heads(of: names, tag: reference)).map {
            Pin(name: $0, sha: $1.sha, role: $1.released ? .released : .row)
        }
        var members = try await Self.members(snapshot, in: fleet)
        while true {
            let absent = Rule::Rule.Composition.absences(among: members, organization: Rule.organization).map(\.name)
            guard !absent.isEmpty else { break }
            let pins = zip(absent, try await Self.heads(of: absent, tag: reference)).map {
                Pin(name: $0, sha: $1.sha, role: $1.released ? .released : .outside)
            }
            snapshot += pins
            members += try await Self.members(pins, in: fleet)
        }
        try Rule.Application.Compose.write(
            JSON.array(snapshot.map(\.json)).serialize() + "\n",
            at: "\(root)/snapshot.json"
        )
        print("snapshot: \(snapshot.count) commits, \(names.count) of the set, in \(root)/snapshot.json")

        let takes = Swift.Dictionary(
            members.map { ("\($0.name)", $0.remotes(in: Rule.organization)) },
            uniquingKeysWith: { first, _ in first }
        )
        let rowNames = Swift.Set(snapshot.filter { $0.role == .row }.map(\.name))
        let rows = members.filter { rowNames.contains("\($0.name)") }
        let manifests = try await release.check(rows, in: fleet, into: "\(root)/manifests")
        guard !closed else {
            let table = Table(version: version, snapshot: snapshot, takes: takes, reasons: manifests)
            for line in table.lines { print(line) }
            return table.wanted.allSatisfy(\.closed) ? 0 : 1
        }

        let directory = "\(root)/composition"
        try Rule.Application.Compose.make(directory)
        let compose = Rule.Application.Compose(into: directory, test: true, timeout: timeout)
        let results = try await compose.test(members, in: File.Directory(try Rule.Application.Compose.path(directory)))
        try Rule.Application.Compose.record(results, in: File.Directory(try Rule.Application.Compose.path(directory))) { _ in false }

        let readiness = try Readiness(
            try await Rule.Inventory.text(ready, from: Readiness.location, as: "census's readiness", option: "--ready")
        )
        let table = Table(
            version: version,
            snapshot: snapshot,
            takes: takes,
            reasons: Table.reasons(of: snapshot, results: results, readiness: readiness, manifests: manifests)
        )
        for line in table.lines { print(line) }
        let code: Swift.Int32 = table.wanted.allSatisfy(\.may) ? 0 : 1
        guard push else {
            print("no tag was made: --push makes the tags")
            return code
        }
        try await Self.push(table, of: members, release: release, as: reference, in: fleet)
        return code
    }

    static func push(
        _ table: Table,
        of members: [Rule::Rule.Composition.Member],
        release: Release,
        as reference: Git.Ref.Name,
        in fleet: Swift.String
    ) async throws(Rule::Rule.Error) {
        let version = release.version
        let order = Rule::Rule.Composition.layers(of: members).flatMap { $0 }.map { "\($0)" }
        let tags = table.tags.sorted { (order.firstIndex(of: $0.name) ?? 0) < (order.firstIndex(of: $1.name) ?? 0) }
        var pushed = 0
        let entries = Swift.Dictionary(members.map { ("\($0.name)", $0.manifests) }, uniquingKeysWith: { first, _ in first })
        for pin in tags {
            do throws(Rule::Rule.Error) {
                let object = try await release.push(pin, as: reference, in: fleet, entries: entries[pin.name] ?? [])
                print("tagged \(pin.name) \(version) at \(object)" + (object == pin.sha ? "" : ", one commit past \(pin.sha)"))
            } catch {
                throw .repository("\(pushed) of \(tags.count) tags were pushed, then \(pin.name) was refused: \(error)")
            }
            pushed += 1
        }
        print("\(pushed) tags \(version) were pushed")
    }
}

extension Rule.Application.Tag {
    static func reference(_ version: Swift.String) throws(Rule::Rule.Error) -> Git.Ref.Name {
        guard !version.isEmpty, !version.contains("/"), let reference = Git.Ref.Name(rawValue: "refs/tags/\(version)") else {
            throw .configuration("--version names the tag, such as 0.1.0; \"\(version)\" cannot be a tag's name")
        }
        return reference
    }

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

    static func heads(
        of names: [Swift.String],
        tag: Git.Ref.Name
    ) async throws(Rule::Rule.Error) -> [(sha: Swift.String, released: Swift.Bool)] {
        let read: [Swift.Result<(sha: Swift.String, released: Swift.Bool), Rule::Rule.Error>] = await Async.Fanout(jobs: 16).map(names) { name in
            do throws(Rule::Rule.Error) {
                return .success(
                    try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in try head(of: name, tag: tag) }
                )
            } catch {
                return .failure(error)
            }
        }
        var heads: [(sha: Swift.String, released: Swift.Bool)] = []
        for result in read {
            switch result {
            case .success(let head): heads.append(head)
            case .failure(let error): throw error
            }
        }
        return heads
    }

    private static func head(
        of name: Swift.String,
        tag: Git.Ref.Name
    ) throws(Rule::Rule.Error) -> (sha: Swift.String, released: Swift.Bool) {
        let address = "https://github.com/\(Rule.organization)/\(name)"
        let client = Git.Client()
        do throws(Git.Client.Error) {
            do throws(Git.Client.Error) {
                return (try client.probe(address, ref: tag).object.description, true)
            } catch {
                guard case .missing = error else { throw error }
            }
            return (try client.probe(address, ref: try Rule.Application.Sweep.reference("refs/heads/main")).object.description, false)
        } catch {
            throw .repository("cannot read the tag and the head of main of \(address): \(error)")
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
