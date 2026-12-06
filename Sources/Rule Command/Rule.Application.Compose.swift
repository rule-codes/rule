import Async_Fanout
import Cardinal
public import Command
import Console
import Either
import File_System
import Git
import Rule_Composition
public import Rule_Model
import JSON
import Kernel
import Package_Manager
import Process
import Thread_Pool

extension Rule.Application {
    /// `rule codes compose` — one package over a list of repositories, so that one `swift build` builds all of
    /// them and one `swift test` runs all of their tests.
    ///
    /// A repository is a checkout on disk or a name in rule-codes, which is cloned into the composition's
    /// `checkouts` when it is not there yet. `Rule.Composition` says what is written and why.
    public struct Compose: Sendable, Command::Command.`Protocol` {
        public var repositories: [Swift.String]
        public var into: Swift.String
        public var defaults: Swift.Bool
        public var lenient: Swift.Bool
        public var untested: [Swift.String]
        public var tested: [Swift.String]
        public var untraited: [Swift.String]
        public var unlaunched: [Swift.String]
        public var test: Swift.Bool
        public var build: Swift.Bool
        public var xcodebuild: Swift.Bool
        public var platform: Swift.String
        public var configuration: Swift.String
        public var timeout: Swift.Int?
        public var rounds: Swift.Int?
        public var parts: Swift.Int?
        public var loops: Swift.Bool

        public init(
            repositories: [Swift.String] = [],
            into: Swift.String = "composition",
            defaults: Swift.Bool = false,
            lenient: Swift.Bool = false,
            untested: [Swift.String] = [],
            tested: [Swift.String] = [],
            untraited: [Swift.String] = [],
            unlaunched: [Swift.String] = [],
            test: Swift.Bool = false,
            build: Swift.Bool = false,
            xcodebuild: Swift.Bool = false,
            platform: Swift.String = "",
            configuration: Swift.String = "debug",
            timeout: Swift.Int? = nil,
            rounds: Swift.Int? = nil,
            parts: Swift.Int? = nil,
            loops: Swift.Bool = false
        ) {
            self.loops = loops
            self.parts = parts
            self.rounds = rounds
            self.test = test
            self.build = build
            self.xcodebuild = xcodebuild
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
            self.lenient = lenient
        }
    }
}

extension Rule.Application.Compose {
    public static var configuration: Command::Command.Configuration {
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
                states. A repository of rule-codes that one of the list takes from its address and that the list \
                does not name is cloned and added, and named, because a fetched package that names one of the \
                list by address keeps SwiftPM 6.4 from ever loading the graph; --test stops, with the names, when \
                a fetched package outside rule-codes does so. Every trait a repository declares is on, because a test of a target behind a trait needs \
                it; one graph has one set of traits for each package, so when a trait of one repository breaks \
                another, --without-traits <repository> turns on that repository's default traits only, and \
                --default-traits does so for all. A repository that treats warnings as errors stops the build at its first \
                module that uses a deprecated name; --deprecations-as-warnings makes such a use a warning in every \
                repository, so that one build reports every use for rule codes rename. One test target that does not compile \
                stops every test, so --without-tests <repository> keeps a repository and leaves its tests out; \
                --with-tests <repository> keeps the tests of the repositories it names only, and with --test \
                only they get a result. A \
                repository's executables are built beside the test binary, where a test that starts a helper \
                program looks for it, and so are its dynamic libraries, for a test that loads one at run time; \
                --without-executables <repository> leaves both out. \
                Run it again after a manifest changed or a top-level file was added; a change to a \
                source file needs no new run. --test also builds the package and runs each repository's tests \
                in a run of their own; on macOS that run starts the repository's test bundle itself, because a \
                filtered swift test first lists every bundle of the package. --build builds the package and runs no \
                test. Both build in rounds: a repository whose tests do not compile stays \
                without its tests, and one whose sources do not compile is left out with every repository that \
                depends on it, and the rest is built again, at most --rounds times. swift build ends at its first \
                failing target, so when three rounds have not built, each repository left is built alone, layer by \
                layer (those that depend on no other first), and only when every repository it depends on built: \
                each failure is named in one round. --xcodebuild (macOS, with --build) builds instead with one \
                xcodebuild build-for-testing in <directory>/.xcodebuild, which goes on with every target that does \
                not depend on a failed one and so names every failure in one build. It gives one result for each repository: its commit, the platform, its \
                state (green, red, excepted, notbuilt or notrun), its first error and its number of tests. The \
                results are written as JSON Lines to <directory>/results.jsonl and each run's output to \
                <directory>/logs, where it arrives while the run goes on. --parts <files> writes no package and prints, as JSON, the parts one \
                composition of all the repositories is split into so that each fits a machine's memory: each part \
                tests some repositories of one layer group (atoms and molecules, standards, the rest) and holds \
                every repository they depend on, within a budget of Swift files (or within its first repository's \
                closure when that alone is larger). Run each part with its members, --with-tests for each tested \
                repository, and --test. Two repositories that declare one target name cannot both be in the \
                package: the one folded into the other (the longer of two names where one is the other with a \
                suffix, else the one whose name begins the target's name, else the later name) is left out with \
                every repository that depends on it, and named. The exit status is 0 when the package is written and, with --test, every \
                repository is green or excepted; 1 when one is not; 2 when the package could not be written. A loop is \
                a set of repositories that reach each other through their dependencies, a dependency that only \
                tests use included: SwiftPM resolves it, but it has no bottom-up order to tag or build in. Every \
                run names each loop on standard error; --loops writes no package, names each loop on standard \
                output with one way round it, and exits 1 when there is one.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.into,
                name: .long(.literal("into")),
                placeholder: "directory",
                help: .init(abstract: "The directory to write the package into (default: composition).")
            )
            Command::Command.Flag(
                \.defaults,
                name: .long(.literal("default-traits")),
                help: .init(abstract: "Turn on each repository's default traits only, not every trait it declares.")
            )
            Command::Command.Flag(
                \.lenient,
                name: .long(.literal("deprecations-as-warnings")),
                help: .init(abstract: "A use of a deprecated name is a warning in every repository, so one build reports every use.")
            )
            Command::Command.Option<Self, Swift.String>.Many(
                \.untested,
                name: .long(.literal("without-tests")),
                placeholder: "repository",
                help: .init(abstract: "Keep this repository in the package and leave its tests out. Repeat it.")
            )
            Command::Command.Option<Self, Swift.String>.Many(
                \.tested,
                name: .long(.literal("with-tests")),
                placeholder: "repository",
                help: .init(abstract: "Test this repository only, and others that are named so; the rest is built for it. Repeat it.")
            )
            Command::Command.Option<Self, Swift.String>.Many(
                \.untraited,
                name: .long(.literal("without-traits")),
                placeholder: "repository",
                help: .init(abstract: "Turn on this repository's default traits only. Repeat it.")
            )
            Command::Command.Option<Self, Swift.String>.Many(
                \.unlaunched,
                name: .long(.literal("without-executables")),
                placeholder: "repository",
                help: .init(abstract: "Keep this repository in the package and leave its executables and dynamic libraries out. Repeat it.")
            )
            Command::Command.Flag(
                \.test,
                name: .long(.literal("test")),
                help: .init(abstract: "Also build the package, run each repository's tests alone, and write one result for each.")
            )
            Command::Command.Flag(
                \.build,
                name: .long(.literal("build")),
                help: .init(abstract: "Also build the package, and write one result for each repository; no test runs.")
            )
            Command::Command.Flag(
                \.xcodebuild,
                name: .long(.literal("xcodebuild")),
                help: .init(abstract: "With --build, on macOS: build with xcodebuild, which goes on past a failing package.")
            )
            Command::Command.Option(
                \.platform,
                name: .long(.literal("platform")),
                placeholder: "name",
                help: .init(abstract: "With --test or --build, the platform the results name (default: linux, macos or windows).")
            )
            Command::Command.Option(
                \.configuration,
                name: .long(.literal("configuration")),
                placeholder: "debug|release",
                help: .init(abstract: "With --test or --build, the build configuration (default: debug).")
            )
            Command::Command.Option(
                \.timeout,
                name: .long(.literal("test-timeout")),
                placeholder: "seconds",
                help: .init(abstract: "With --test, the time one repository's tests may take (default: 1800).")
            )
            Command::Command.Option(
                \.rounds,
                name: .long(.literal("rounds")),
                placeholder: "count",
                help: .init(abstract: "With --test or --build, the builds it may try, each without what did not compile (default: 16).")
            )
            Command::Command.Option(
                \.parts,
                name: .long(.literal("parts")),
                placeholder: "files",
                help: .init(abstract: "Write no package: print the parts the repositories split into, each within this many Swift files.")
            )
            Command::Command.Flag(
                \.loops,
                name: .long(.literal("loops")),
                help: .init(abstract: "Write no package: name every loop in the repositories' dependencies, test dependencies included.")
            )
            Command::Command.Positional<Self, Swift.String>.Many(
                \.repositories,
                name: "repositories",
                placeholder: "repository",
                arity: .atLeast(1),
                help: .init(abstract: "A checkout's directory, or the name of a repository in rule-codes.")
            )
        }
    }

    public mutating func run() async throws(Rule_Model::Rule.Error) {
        do throws(Rule_Model::Rule.Error) {
            guard ["debug", "release"].contains(configuration) else {
                throw .configuration("--configuration is debug or release, not \(configuration)")
            }
            guard !(test && build) else { throw .configuration("--test and --build: --test builds already") }
            guard !xcodebuild || build else { throw .configuration("--xcodebuild goes with --build") }
            #if !os(macOS)
                guard !xcodebuild else { throw .configuration("--xcodebuild needs macOS") }
            #endif
            let failed = try await compose()
            if failed { Process.Exit.normal(1) }
        } catch {
            Console.Output.error("rule codes compose: \(error)\n")
            Process.Exit.normal(2)
        }
    }

    /// Writes the composition and, with `--test`, builds and tests it; whether a repository is not green.
    private func compose() async throws(Rule_Model::Rule.Error) -> Swift.Bool {
        let into = into
        let repositories = repositories
        let (directory, checkouts) = try await Self.blocking { () throws(Rule_Model::Rule.Error) in
            let directory = try Self.directory(into)
            var checkouts: [File.Directory] = []
            for repository in repositories {
                checkouts.append(try Self.checkout(of: repository, under: directory))
            }
            return (directory, checkouts)
        }
        let read: [Swift.Result<Rule_Model::Rule.Composition.Member, Rule_Model::Rule.Error>] = await Async.Fanout().map(checkouts) {
            checkout in
            do throws(Rule_Model::Rule.Error) {
                return .success(
                    try await Self.blocking { () throws(Rule_Model::Rule.Error) in try Rule_Model::Rule.Composition.Member(checkout: checkout) }
                )
            } catch {
                return .failure(error)
            }
        }
        var members: [Rule_Model::Rule.Composition.Member] = []
        for result in read {
            switch result {
            case .success(var member):
                member.tested = Rule_Model::Rule.Composition.Member.tested(member.name, without: untested, with: tested)
                member.traited = !untraited.contains("\(member.name)")
                member.launched = !unlaunched.contains("\(member.name)")
                members.append(member)
            case .failure(let error): throw error
            }
        }
        members = try await close(members, under: directory)
        let loops = Rule_Model::Rule.Composition.loops(among: members)
        if self.loops {
            for loop in loops { print("loop of \(loop.line)") }
            print("\(members.count) packages, \(loops.count) loops")
            return !loops.isEmpty
        }
        for loop in loops {
            Console.Output.error("loop of \(loop.line): it has no bottom-up order\n")
        }
        if let budget = parts {
            let plan = Rule_Model::Rule.Composition.Plan(
                nodes: try await Self.nodes(of: members),
                budget: budget,
                tested: tested.isEmpty ? nil : Swift.Set(tested),
                prefix: platform.isEmpty ? Self.platformName : platform
            )
            print(plan.json.json.serialize(layout: true ? .indented : .compacted, keys: false ? .sorted : .preserved))
            return false
        }
        let unknown = tested.filter { name in !members.contains { "\($0.name)" == name } }
        guard unknown.isEmpty else {
            throw .configuration("--with-tests names \(unknown.joined(separator: ", ")), which the list of repositories does not")
        }
        if build {
            let results = try await built(members, in: directory)
            try Self.record(results, in: directory) { $0.state != .green }
            let failing = results.filter { $0.state.failed }
            print("\(results.count - failing.count) of \(results.count) repositories build; \(failing.count) do not")
            return !failing.isEmpty
        }
        if test {
            let results = try await self.test(members, in: directory)
            try Self.record(results, in: directory)
            return results.contains { $0.state.failed }
        }
        let composition = try Rule_Model::Rule.Composition(members, traits: defaults ? .defaults : .declared, deprecations: lenient ? .warnings : .stated)
        try await Self.blocking { () throws(Rule_Model::Rule.Error) in try composition.write(into: directory) }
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

    /// The members with every repository of the organization that one of them takes from its address and that the
    /// list does not name: each is cloned into the composition's `checkouts`, read and named on standard output,
    /// until none is left. A composition that leaves one at its address never ends loading its graph.
    private func close(
        _ given: [Rule_Model::Rule.Composition.Member],
        under directory: File.Directory
    ) async throws(Rule_Model::Rule.Error) -> [Rule_Model::Rule.Composition.Member] {
        var members = given
        while true {
            let absences = Rule_Model::Rule.Composition.absences(among: members, organization: Rule.organization)
            guard !absences.isEmpty else { return members }
            for absence in absences {
                let users = absence.users.map { "\($0)" }.joined(separator: ", ")
                var member: Rule_Model::Rule.Composition.Member
                do throws(Rule_Model::Rule.Error) {
                    member = try await Self.blocking { () throws(Rule_Model::Rule.Error) in
                        try Rule_Model::Rule.Composition.Member(checkout: try Self.checkout(of: absence.name, under: directory))
                    }
                } catch {
                    throw .repository("cannot add \(absence.name), taken from its address by \(users): \(error)")
                }
                member.tested = Rule_Model::Rule.Composition.Member.tested(member.name, without: untested, with: tested)
                member.traited = !untraited.contains("\(member.name)")
                member.launched = !unlaunched.contains("\(member.name)")
                members.append(member)
                print("added: \(absence.name): the list does not name it; taken from its address by \(users)")
            }
        }
    }

    /// Runs work that blocks its thread (a tool that is waited for, a file written) on a thread of the shared
    /// pool, so that no thread of the async runtime waits.
    static func blocking<Value: Sendable>(
        _ work: @escaping @Sendable () throws(Rule_Model::Rule.Error) -> Value
    ) async throws(Rule_Model::Rule.Error) -> Value {
        do throws(Either<Kernel.Thread.Pool.Error, Rule_Model::Rule.Error>) {
            return try await Kernel.Thread.Pool.shared.run(work)
        } catch {
            switch error {
            case .left(let error): throw .process("the thread pool did not run the work: \(error)")
            case .right(let error): throw error
            }
        }
    }

    /// The composition's directory as an absolute path; it is made when it is not there.
    private static func directory(_ text: Swift.String) throws(Rule_Model::Rule.Error) -> File.Directory {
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
    ) throws(Rule_Model::Rule.Error)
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
        let address = "https://github.com/\(Rule.organization)/\(repository)"
        do throws(Git.Client.Error) {
            try Git.Client().clone(address, depth: 1 as Cardinal, to: clone)
        } catch {
            throw .repository("cannot clone \(address): \(error)")
        }
        return File.Directory(clone)
    }

    static func path(_ text: Swift.String) throws(Rule_Model::Rule.Error) -> File.Path {
        do throws(File.Path.Error) {
            return try File.Path(text)
        } catch {
            throw .filesystem("\(text) is not a path: \(error)")
        }
    }
}
