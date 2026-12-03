import Async_Fanout
public import Command
public import Command_Schema
import Console
import Either
import File_System
import Git_Foundation
import Institute_Composition
public import Institute_Model
import JSON
import Kernel
import Package_Manager
import Process
import Thread_Pool

extension Institute.Application {
    /// `rule codes compose` — one package over a list of repositories, so that one `swift build` builds all of
    /// them and one `swift test` runs all of their tests.
    ///
    /// A repository is a checkout on disk or a name in rule-codes, which is cloned into the composition's
    /// `checkouts` when it is not there yet. `Institute.Composition` says what is written and why.
    public struct Compose: Sendable, Command_Schema::Command.`Protocol` {
        public var repositories: [Swift.String]
        public var into: Swift.String
        public var defaults: Swift.Bool
        public var untested: [Swift.String]
        public var tested: [Swift.String]
        public var untraited: [Swift.String]
        public var unlaunched: [Swift.String]
        public var test: Swift.Bool
        public var platform: Swift.String
        public var configuration: Swift.String
        public var timeout: Swift.Int?
        public var rounds: Swift.Int?
        public var parts: Swift.Int?

        public init(
            repositories: [Swift.String] = [],
            into: Swift.String = "composition",
            defaults: Swift.Bool = false,
            untested: [Swift.String] = [],
            tested: [Swift.String] = [],
            untraited: [Swift.String] = [],
            unlaunched: [Swift.String] = [],
            test: Swift.Bool = false,
            platform: Swift.String = "",
            configuration: Swift.String = "debug",
            timeout: Swift.Int? = nil,
            rounds: Swift.Int? = nil,
            parts: Swift.Int? = nil
        ) {
            self.parts = parts
            self.rounds = rounds
            self.test = test
            self.platform = platform
            self.configuration = configuration
            self.timeout = timeout
            self.unlaunched = unlaunched
            self.untraited = untraited
            self.untested = untested
            self.tested = tested
            self.repositories = repositories
            self.into = into
            self.defaults = defaults
        }
    }
}

extension Institute.Application.Compose {
    public static var configuration: Command_Schema::Command.Configuration {
        .init(
            name: "compose",
            abstract: "Write one package that builds and tests a list of repositories.",
            discussion: """
                Each argument is a directory that holds a Package.swift, or the name of a repository in \
                rule-codes, which is cloned into <directory>/checkouts unless it is there already. The package \
                is written into --into (default: composition). In that directory, swift build builds every \
                target of every repository, its executables too, and swift test runs every test: each repository's tests are one \
                test target, named "<repository> (package)", so a failing run names its repository, and a \
                compiler's message carries the path of the checkout. A dependency on a repository of the list \
                is taken from its checkout; any other dependency is fetched from the address its manifest \
                states. Every trait a repository declares is on, because a test of a target behind a trait needs \
                it; one graph has one set of traits for each package, so when a trait of one repository breaks \
                another, --without-traits <repository> turns on that repository's default traits only, and \
                --default-traits does so for all. One test target that does not compile \
                stops every test, so --without-tests <repository> keeps a repository and leaves its tests out; \
                --with-tests <repository> keeps the tests of the repositories it names only, and with --test \
                only they get a result. A \
                repository's executables are built beside the test binary, where a test that starts a helper \
                program looks for it, and so are its dynamic libraries, for a test that loads one at run time; \
                --without-executables <repository> leaves both out. \
                Run it again after a manifest changed or a top-level file was added; a change to a \
                source file needs no new run. --test also builds the package and runs each repository's tests \
                in a run of their own. It builds in rounds: a repository whose tests do not compile stays \
                without its tests, and one whose sources do not compile is left out with every repository that \
                depends on it, and the rest is built again, at most --rounds times. It gives one result for each repository: its commit, the platform, its \
                state (green, red, excepted, notbuilt or notrun), its first error and its number of tests. The \
                results are written as JSON Lines to <directory>/results.jsonl and each run's output to \
                <directory>/logs. --parts <files> writes no package and prints, as JSON, the parts one \
                composition of all the repositories is split into so that each fits a machine's memory: each part \
                tests some repositories of one layer group (atoms and molecules, standards, the rest) and holds \
                every repository they depend on, within a budget of Swift files (or within its first repository's \
                closure when that alone is larger). Run each part with its members, --with-tests for each tested \
                repository, and --test. Two repositories that declare one target name cannot both be in the \
                package: the one folded into the other (the longer of two names where one is the other with a \
                suffix, else the one whose name begins the target's name, else the later name) is left out with \
                every repository that depends on it, and named. The exit status is 0 when the package is written and, with --test, every \
                repository is green or excepted; 1 when one is not; 2 when the package could not be written.
                """
        )
    }

    public static var schema: Command_Schema::Command.Schema.Definition<Self> {
        .init {
            Command_Schema::Command.Option(
                \.into,
                name: .long(.literal("into")),
                placeholder: "directory",
                help: .init(abstract: "The directory to write the package into (default: composition).")
            )
            Command_Schema::Command.Flag(
                \.defaults,
                name: .long(.literal("default-traits")),
                help: .init(abstract: "Turn on each repository's default traits only, not every trait it declares.")
            )
            Command_Schema::Command.Option<Self, Swift.String>.Many(
                \.untested,
                name: .long(.literal("without-tests")),
                placeholder: "repository",
                help: .init(abstract: "Keep this repository in the package and leave its tests out. Repeat it.")
            )
            Command_Schema::Command.Option<Self, Swift.String>.Many(
                \.tested,
                name: .long(.literal("with-tests")),
                placeholder: "repository",
                help: .init(abstract: "Test this repository only, and others that are named so; the rest is built for it. Repeat it.")
            )
            Command_Schema::Command.Option<Self, Swift.String>.Many(
                \.untraited,
                name: .long(.literal("without-traits")),
                placeholder: "repository",
                help: .init(abstract: "Turn on this repository's default traits only. Repeat it.")
            )
            Command_Schema::Command.Option<Self, Swift.String>.Many(
                \.unlaunched,
                name: .long(.literal("without-executables")),
                placeholder: "repository",
                help: .init(abstract: "Keep this repository in the package and leave its executables and dynamic libraries out. Repeat it.")
            )
            Command_Schema::Command.Flag(
                \.test,
                name: .long(.literal("test")),
                help: .init(abstract: "Also build the package, run each repository's tests alone, and write one result for each.")
            )
            Command_Schema::Command.Option(
                \.platform,
                name: .long(.literal("platform")),
                placeholder: "name",
                help: .init(abstract: "With --test, the platform the results name (default: linux, macos or windows).")
            )
            Command_Schema::Command.Option(
                \.configuration,
                name: .long(.literal("configuration")),
                placeholder: "debug|release",
                help: .init(abstract: "With --test, the build configuration (default: debug).")
            )
            Command_Schema::Command.Option(
                \.timeout,
                name: .long(.literal("test-timeout")),
                placeholder: "seconds",
                help: .init(abstract: "With --test, the time one repository's tests may take (default: 1800).")
            )
            Command_Schema::Command.Option(
                \.rounds,
                name: .long(.literal("rounds")),
                placeholder: "count",
                help: .init(abstract: "With --test, the builds it may try, each without what did not compile (default: 16).")
            )
            Command_Schema::Command.Option(
                \.parts,
                name: .long(.literal("parts")),
                placeholder: "files",
                help: .init(abstract: "Write no package: print the parts the repositories split into, each within this many Swift files.")
            )
            Command_Schema::Command.Positional<Self, Swift.String>.Many(
                \.repositories,
                name: "repositories",
                placeholder: "repository",
                arity: .atLeast(1),
                help: .init(abstract: "A checkout's directory, or the name of a repository in rule-codes.")
            )
        }
    }

    public mutating func run() async throws(Institute.Error) {
        do throws(Institute.Error) {
            guard ["debug", "release"].contains(configuration) else {
                throw .configuration("--configuration is debug or release, not \(configuration)")
            }
            let failed = try await compose()
            if failed { Process.Exit.normal(1) }
        } catch {
            Console.Output.error("rule codes compose: \(error)\n")
            Process.Exit.normal(2)
        }
    }

    /// Writes the composition and, with `--test`, builds and tests it; whether a repository is not green.
    private func compose() async throws(Institute.Error) -> Swift.Bool {
        let into = into
        let repositories = repositories
        let (directory, checkouts) = try await Self.blocking { () throws(Institute.Error) in
            let directory = try Self.directory(into)
            var checkouts: [File.Directory] = []
            for repository in repositories {
                checkouts.append(try Self.checkout(of: repository, under: directory))
            }
            return (directory, checkouts)
        }
        let read: [Swift.Result<Institute.Composition.Member, Institute.Error>] = await Async.Fanout().mapAsync(checkouts) {
            checkout in
            do throws(Institute.Error) {
                return .success(
                    try await Self.blocking { () throws(Institute.Error) in try Institute.Composition.Member(checkout: checkout) }
                )
            } catch {
                return .failure(error)
            }
        }
        var members: [Institute.Composition.Member] = []
        for result in read {
            switch result {
            case .success(var member):
                member.tested = Institute.Composition.Member.tested(member.name, without: untested, with: tested)
                member.traited = !untraited.contains("\(member.name)")
                member.launched = !unlaunched.contains("\(member.name)")
                members.append(member)
            case .failure(let error): throw error
            }
        }
        if let budget = parts {
            let plan = Institute.Composition.Plan(
                nodes: try await Self.nodes(of: members),
                budget: budget,
                tested: tested.isEmpty ? nil : Swift.Set(tested),
                prefix: platform.isEmpty ? Self.platformName : platform
            )
            print(plan.json.jsonString(pretty: true, sortKeys: false))
            return false
        }
        let unknown = tested.filter { name in !members.contains { "\($0.name)" == name } }
        guard unknown.isEmpty else {
            throw .configuration("--with-tests names \(unknown.joined(separator: ", ")), which the list of repositories does not")
        }
        if test {
            let results = try await self.test(members, in: directory)
            try Self.record(results, in: directory)
            return results.contains { $0.state.failed }
        }
        let composition = try Institute.Composition(members, traits: defaults ? .defaults : .declared)
        try await Self.blocking { () throws(Institute.Error) in try composition.write(into: directory) }
        for departure in composition.departures {
            print("left out: \(departure.member): \(departure.detail)")
        }
        for member in composition.members {
            for target in member.omitted {
                print("left out: the test target \"\(target.name)\" of \(member.name): --without-tests names the repository")
            }
        }
        let tested = composition.members.filter { !$0.tests.isEmpty }.count
        let executables = composition.members.reduce(0) { $0 + $1.executables.count }
        print("\(directory.path): \(composition.members.count) packages, \(tested) with tests, \(executables) executables")
        print("  cd \(directory.path) && swift build && swift test")
        return false
    }

    /// Runs work that blocks its thread (a tool that is waited for, a file written) on a thread of the shared
    /// pool, so that no thread of the async runtime waits.
    static func blocking<Value: Sendable>(
        _ work: @escaping @Sendable () throws(Institute.Error) -> Value
    ) async throws(Institute.Error) -> Value {
        do throws(Either<Kernel.Thread.Pool.Error, Institute.Error>) {
            return try await Kernel.Thread.Pool.shared.run(work)
        } catch {
            switch error {
            case .left(let error): throw .process("the thread pool did not run the work: \(error)")
            case .right(let error): throw error
            }
        }
    }

    /// The composition's directory as an absolute path; it is made when it is not there.
    private static func directory(_ text: Swift.String) throws(Institute.Error) -> File.Directory {
        let stated = try path(text)
        do throws(File.System.Create.Directory.Error) {
            try File.Directory(stated).create.recursive()
        } catch {
            throw .filesystem("cannot create \(text): \(error)")
        }
        do throws(File.System.Canonical.Error) {
            return File.Directory(try File.System.Canonical.resolve(stated))
        } catch {
            throw .filesystem("cannot resolve \(text): \(error)")
        }
    }

    /// The checkout an argument names: the directory it is, or the clone of the repository of that name.
    private static func checkout(
        of repository: Swift.String,
        under directory: File.Directory
    ) throws(Institute.Error)
        -> File.Directory
    {
        let stated = try path(repository)
        if File(stated).stat.isDirectory {
            do throws(File.System.Canonical.Error) {
                return File.Directory(try File.System.Canonical.resolve(stated))
            } catch {
                throw .filesystem("cannot resolve \(repository): \(error)")
            }
        }
        guard !repository.contains("/"), !repository.hasPrefix(".") else {
            throw .configuration("\(repository) is neither a directory nor the name of a repository")
        }
        let clone = try path("\(directory.path)/checkouts/\(repository)")
        if File(clone).stat.isDirectory { return File.Directory(clone) }
        let address = "https://github.com/\(Institute.organization)/\(repository)"
        do throws(Git.Client.Error) {
            try Git.Client().clone(address, depth: 1, to: clone)
        } catch {
            throw .repository("cannot clone \(address): \(error)")
        }
        return File.Directory(clone)
    }

    static func path(_ text: Swift.String) throws(Institute.Error) -> File.Path {
        do throws(File.Path.Error) {
            return try File.Path(text)
        } catch {
            throw .filesystem("\(text) is not a path: \(error)")
        }
    }
}
