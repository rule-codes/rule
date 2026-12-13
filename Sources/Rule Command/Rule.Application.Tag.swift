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
        package var timeout: Swift.Int?

        package init(
            repositories: [Swift.String] = [],
            version: Swift.String = "",
            into: Swift.String = "tag",
            ready: Swift.String = "",
            push: Swift.Bool = false,
            timeout: Swift.Int? = nil
        ) {
            self.repositories = repositories
            self.version = version
            self.into = into
            self.ready = ready
            self.push = push
            self.timeout = timeout
        }
    }
}

extension Rule.Application.Tag {
    package static var configuration: Command::Command.Configuration {
        .init(
            name: "tag",
            abstract: "Pin the heads of a set of repositories, check them together once, and say which may be tagged.",
            discussion: """
                Each argument is the name of a repository in rule-codes; together they are the set to tag. The \
                command reads each one's head of main and writes the snapshot, one commit for each repository, \
                to <directory>/snapshot.json ([{"name", "sha", "tagged"}]). It fetches exactly those commits into \
                <directory>/fleet and checks them together once: one composition of them, in \
                <directory>/composition, is built and each repository's tests run, as rule codes compose --test \
                does. A repository of rule-codes that one of the set takes from its address and that the set does \
                not name is pinned at its head too, written to the snapshot with tagged false, and built in the \
                composition without its tests; it gets no tag. Each commit of the set must also be ready by \
                census's own count (lint, platform checks, validate, allocations), read from rule.codes or from \
                --ready: census must have read that commit and found nothing missing, with an excepted item \
                counting as census counts it. The command prints one line for each repository: its commit, and \
                whether it may be tagged, with every reason when it may not. Main may move on meanwhile: the \
                verdicts and the tags are of the snapshot's commits. Without --push the command changes nothing \
                outside <directory>. With --push, and only when every row may be tagged, it makes the tag \
                <version> on each commit of the set by pushing the commit as that tag, repositories that depend on \
                no other first; when one row may not, it makes no tag for any. The exit status is 0 when every \
                repository may be tagged (and, with --push, every tag was pushed), 1 when one may not, 2 when the \
                command could not do its work.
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
                help: .init(abstract: "Make the tags and push them, when every repository may be tagged.")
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
            code = try await tag()
        } catch {
            Console.Output.error("rule codes tag: \(error)\n")
            code = 2
        }
        Process.Exit.normal(code)
    }

    private func tag() async throws(Rule::Rule.Error) -> Swift.Int32 {
        let reference = try Self.reference(version)
        let names = try Self.names(repositories)
        let root = try Self.root(into)
        let fleet = "\(root)/fleet"
        Rule.Application.Sweep.remove(fleet)
        try Rule.Application.Compose.make(fleet)

        var existing: Swift.Set<Swift.String> = []
        var snapshot: [Pin] = []
        for (name, head) in zip(names, try await Self.heads(of: names, tag: reference)) {
            snapshot.append(.init(name: name, sha: head.sha))
            if head.tagged { existing.insert(name) }
        }
        var members = try await Self.members(snapshot, in: fleet)
        while true {
            let absent = Rule::Rule.Composition.absences(among: members, organization: Rule.organization).map(\.name)
            guard !absent.isEmpty else { break }
            let pins = zip(absent, try await Self.heads(of: absent, tag: nil)).map { Pin(name: $0, sha: $1.sha, tagged: false) }
            snapshot += pins
            members += try await Self.members(pins, in: fleet)
        }
        try Rule.Application.Compose.write(
            JSON.array(snapshot.map(\.json)).serialize() + "\n",
            at: "\(root)/snapshot.json"
        )
        print("snapshot: \(snapshot.count) commits, \(names.count) of the set, in \(root)/snapshot.json")

        let directory = "\(root)/composition"
        try Rule.Application.Compose.make(directory)
        let compose = Rule.Application.Compose(into: directory, test: true, timeout: timeout)
        let results = try await compose.test(members, in: File.Directory(try Rule.Application.Compose.path(directory)))
        try Rule.Application.Compose.record(results, in: File.Directory(try Rule.Application.Compose.path(directory))) { _ in false }

        let readiness = try Readiness(
            try await Rule.Inventory.text(ready, from: Readiness.location, as: "census's readiness", option: "--ready")
        )
        let table = Table(version: version, snapshot: snapshot, results: results, readiness: readiness, existing: existing)
        for line in table.lines { print(line) }
        guard !table.tags.isEmpty else { return 1 }
        guard push else {
            print("no tag was made: --push makes the tags")
            return 0
        }
        let order = Rule::Rule.Composition.layers(of: members).flatMap { $0 }.map { "\($0)" }
        let tags = table.tags.sorted { (order.firstIndex(of: $0.name) ?? 0) < (order.firstIndex(of: $1.name) ?? 0) }
        var pushed = 0
        for pin in tags {
            do throws(Rule::Rule.Error) {
                try await Self.push(pin, as: reference, from: "\(fleet)/\(pin.name)")
            } catch {
                throw .repository("\(pushed) of \(tags.count) tags were pushed, then \(pin.name) was refused: \(error)")
            }
            pushed += 1
            print("tagged \(pin.name) \(version) at \(pin.sha)")
        }
        print("\(pushed) tags \(version) were pushed")
        return 0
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

    private static func root(_ text: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
        try Rule.Application.Compose.make(text)
        let stated = try Rule.Application.Compose.path(text)
        do throws(File.System.Canonical.Error) {
            return "\(try File.System.Canonical.resolve(stated))"
        } catch {
            throw .filesystem("cannot resolve \(text): \(error)")
        }
    }

    private static func heads(
        of names: [Swift.String],
        tag: Git.Ref.Name?
    ) async throws(Rule::Rule.Error) -> [(sha: Swift.String, tagged: Swift.Bool)] {
        let read: [Swift.Result<(sha: Swift.String, tagged: Swift.Bool), Rule::Rule.Error>] = await Async.Fanout(jobs: 16).map(names) { name in
            do throws(Rule::Rule.Error) {
                return .success(
                    try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in try head(of: name, tag: tag) }
                )
            } catch {
                return .failure(error)
            }
        }
        var heads: [(sha: Swift.String, tagged: Swift.Bool)] = []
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
        tag: Git.Ref.Name?
    ) throws(Rule::Rule.Error) -> (sha: Swift.String, tagged: Swift.Bool) {
        let address = "https://github.com/\(Rule.organization)/\(name)"
        let client = Git.Client()
        do throws(Git.Client.Error) {
            let head = try client.probe(address, ref: try Rule.Application.Sweep.reference("refs/heads/main"))
            guard let tag else { return (head.object.description, false) }
            do throws(Git.Client.Error) {
                _ = try client.probe(address, ref: tag)
                return (head.object.description, true)
            } catch {
                guard case .missing = error else { throw error }
                return (head.object.description, false)
            }
        } catch {
            throw .repository("cannot read the head of main of \(address): \(error)")
        }
    }

    private static func members(
        _ pins: [Pin],
        in fleet: Swift.String
    ) async throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Member] {
        let heads = Swift.Dictionary(pins.map { ($0.name, $0.sha) }, uniquingKeysWith: { first, _ in first })
        let failed = await Rule.Application.Sweep.fetch(pins.map(\.name), heads: heads, into: fleet)
        if let failure = failed.first { throw .repository("\(failure.name): \(failure.error)") }
        let read: [Swift.Result<Rule::Rule.Composition.Member, Rule::Rule.Error>] = await Async.Fanout().map(pins) { pin in
            do throws(Rule::Rule.Error) {
                return .success(
                    try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                        var member = try Rule::Rule.Composition.Member(
                            checkout: File.Directory(try Rule.Application.Compose.path("\(fleet)/\(pin.name)"))
                        )
                        member.tested = pin.tagged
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

    private static func push(
        _ pin: Pin,
        as reference: Git.Ref.Name,
        from checkout: Swift.String
    ) async throws(Rule::Rule.Error) {
        try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
            guard let object = Git.Object.ID(rawValue: pin.sha) else { throw .repository("\(pin.sha) is not a commit") }
            let directory = try Rule.Application.Compose.path(checkout)
            do throws(Git.Client.Error) {
                try Git.Client().push(
                    object,
                    to: "https://github.com/\(Rule.organization)/\(pin.name)",
                    as: reference,
                    at: directory
                )
            } catch {
                throw .repository("\(error)")
            }
        }
    }
}
