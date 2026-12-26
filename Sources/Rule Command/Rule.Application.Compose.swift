#if Command
    import Async_Fanout
    import Cardinal
    package import Command
    import Console
    import Either
    import Environment
    package import File_System
    import Git
    import Git_Client
    import JSON
    import Kernel
    import Package_Manager
    import Package_Manager_Model
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Composition
    import Rule_Fork
    import Rule_Sweep
    import Thread

    extension Rule.Application {
        @Memberwise
        package struct Compose: Sendable, Command::Command.`Protocol` {
            package var repositories: [Swift.String] = []
            package var into: Swift.String = "composition"
            package var defaults: Swift.Bool = false
            package var lenient: Swift.Bool = false
            package var untested: [Swift.String] = []
            package var tested: [Swift.String] = []
            package var untraited: [Swift.String] = []
            package var unlaunched: [Swift.String] = []
            package var test: Swift.Bool = false
            package var build: Swift.Bool = false
            package var xcodebuild: Swift.Bool = false
            package var platform: Swift.String = ""
            package var configuration: Swift.String = "debug"
            package var timeout: Swift.Int?
            package var rounds: Swift.Int?
            package var jobs: Swift.Int?
            package var parts: Swift.Int?
            package var loops: Swift.Bool = false
            package var inventory: Swift.String = ""
            package var weighed: Swift.Bool = false
            package var mirrors: File.Path? = nil
        }
    }

    extension Rule.Application.Compose {
        package static var configuration: Command::Command.Configuration {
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
                    Run it again after a manifest changed or a top-level file was added, and, outside Apple's \
                    platforms, after an XCTest case or test was added: there XCTest finds a case only in a test \
                    target's own sources, so the composition's test target for a repository declares a case for each \
                    XCTest case of the repository and runs its tests from there. Another change to a source file needs \
                    no new run. --test also builds the package and runs each repository's tests \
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
                    tests some repositories of one group of classes (atoms, standards, the rest; a repository's class is \
                    its row's in rule.codes' inventory, fetched from rule.codes or read from --inventory) and holds \
                    every repository they depend on, within a budget of Swift files (or within its first repository's \
                    closure when that alone is larger). Run each part with its members, --with-tests for each tested \
                    repository, and --test. Two repositories that declare one target name cannot both be in the \
                    package: the one folded into the other (the longer of two names where one is the other with a \
                    suffix, else the one whose name begins the target's name, else the later name) is left out with \
                    every repository that depends on it, and named. With --test or --build, a repository that cannot be added leaves out only the repositories of the list that need it, directly or through others: each is notrun, the rest is built and tested, and the one that cannot be added is not named, because it may be private. The exit status is 0 when the package is written and, with --test, every \
                    repository is green or excepted; 1 when one is not; 2 when the package could not be written. A loop is \
                    a set of repositories that reach each other through their dependencies, a dependency that only \
                    tests use included: SwiftPM resolves it, but it has no bottom-up order to tag or build in. Every \
                    run names each loop on standard error; --loops writes no package, names each loop on standard \
                    output with one way round it, and exits 1 when there is one.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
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
                    \.jobs,
                    name: .long(.literal("jobs")),
                    placeholder: "count",
                    help: .init(abstract: "With --test or --build, the compilers swift build runs at once; fewer need less memory (default: swift build's own).")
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
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "file",
                    help: .init(abstract: "With --parts, " + Rule::Rule.Inventory.help)
                )
                Command::Command.Flag(
                    \.weighed,
                    name: .long(.literal("weigh")),
                    help: .init(abstract: "With --build, write compile.jsonl into the directory: the compiler's own CPU milliseconds for each module, by repository.")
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

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                guard ["debug", "release"].contains(configuration) else {
                    throw .configuration("--configuration is debug or release, not \(configuration)")
                }
                if let jobs, jobs < 1 { throw .configuration("--jobs is 1 or more, not \(jobs)") }
                guard !(test && build) else { throw .configuration("--test and --build: --test builds already") }
                guard !xcodebuild || build else { throw .configuration("--xcodebuild goes with --build") }
                guard !weighed || (build && !xcodebuild) else { throw .configuration("--weigh goes with --build, without --xcodebuild") }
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

        private func compose() async throws(Rule::Rule.Error) -> Swift.Bool {
            let into = into
            let directory = try await Self.blocking { () throws(Rule::Rule.Error) in try Self.directory(into) }
            let reading = try await reading(under: directory, leavesOut: build || test)
            let members = reading.members
            let unreadable = reading.unreadable
            let loops = Rule::Rule.Composition.loops(among: members)
            if self.loops {
                for loop in loops { print("loop of \(loop.line)") }
                print("\(members.count) packages, \(loops.count) loops")
                return !loops.isEmpty
            }
            for loop in loops {
                Console.Output.error("loop of \(loop.line): it has no bottom-up order\n")
            }
            if let budget = parts {
                let plan = Rule::Rule.Composition.Plan(
                    nodes: try await Self.nodes(of: members, in: try await Rule::Rule.Inventory.obtain(inventory)),
                    budget: budget,
                    tested: tested.isEmpty ? nil : Swift.Set(tested),
                    prefix: platform.isEmpty ? Self.platformName : platform
                )
                print(plan.json.json.serialize(layout: true ? .indented : .compacted, keys: false ? .sorted : .preserved))
                return false
            }
            let stated = members + unreadable.map(\.member)
            let names = Swift.Set(stated.map { "\($0.name)" })
            let unknown = tested.filter { !names.contains($0) }
            guard unknown.isEmpty else {
                throw .configuration("--with-tests names \(unknown.joined(separator: ", ")), which the list of repositories does not")
            }
            if build {
                let results = try await built(members, unreadable: unreadable, in: directory)
                try Self.record(results, in: directory) { $0.state != .green }
                let failing = results.filter { $0.state.failed }
                print("\(results.count - failing.count) of \(results.count) repositories build; \(failing.count) do not")
                return !failing.isEmpty
            }
            if test {
                let results = try await self.test(members, unreadable: unreadable, in: directory)
                try Self.record(results, in: directory)
                return results.contains { $0.state.failed }
            }
            let composition = try Rule::Rule.Composition(
                members,
                traits: defaults ? .defaults : .declared,
                deprecations: lenient ? .warnings : .stated,
                testing: try await Self.testing()
            )
            try await Self.blocking { () throws(Rule::Rule.Error) in try composition.write(into: directory) }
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

        func members(under directory: File.Directory) async throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Member] {
            try await reading(under: directory, leavesOut: false).members
        }

        func reading(under directory: File.Directory, leavesOut: Swift.Bool) async throws(Rule::Rule.Error) -> Reading {
            let repositories = repositories
            let checkouts = try await Self.checkouts(of: repositories, under: directory)
            let read: [Swift.Result<Rule::Rule.Composition.Member, Rule::Rule.Error>] = await Async.Fanout().map(checkouts) {
                checkout in
                do throws(Rule::Rule.Error) {
                    return .success(
                        try await Self.blocking { () throws(Rule::Rule.Error) in
                            try Rule::Rule.Composition.Member(checkout: checkout, scratch: Self.scratch(of: checkout, under: directory), cache: Self.manifests(under: directory))
                        }
                    )
                } catch {
                    return .failure(error)
                }
            }
            var members: [Rule::Rule.Composition.Member] = []
            for result in read {
                switch result {
                case .success(var member):
                    member.tested = Rule::Rule.Composition.Member.tested(member.name, without: untested, with: tested)
                    member.traited = !untraited.contains("\(member.name)")
                    member.forked = Rule::Rule.Repository.forked(at: "\(member.checkout.path)")
                    member.launched = !unlaunched.contains("\(member.name)")
                    members.append(member)

                case .failure(let error): throw error
                }
            }
            return try await close(members, under: directory, leavesOut: leavesOut)
        }

        private func close(
            _ given: [Rule::Rule.Composition.Member],
            under directory: File.Directory,
            leavesOut: Swift.Bool
        ) async throws(Rule::Rule.Error) -> Reading {
            var members = given
            var unreadable: [Reading.Unreadable] = []
            for line in Self.originals(among: given) { Console.Output.error("rule codes compose: \(line)\n") }
            while true {
                let absences = Rule::Rule.Composition.absences(among: members, organizations: Rule.organizations)
                guard !absences.isEmpty else { return .init(members: members, unreadable: unreadable) }
                let wanted: [(name: Swift.String, users: Swift.String, address: Swift.String?)] = absences.map { absence in
                    (
                        name: absence.name,
                        users: absence.users.map { "\($0)" }.joined(separator: ", "),
                        address: members.lazy.compactMap { $0.address(of: absence.name, in: Rule.organizations) }.first
                    )
                }
                let added: [Swift.Result<Rule::Rule.Composition.Member, Rule::Rule.Error>] = await Async.Fanout(jobs: Self.clones).map(wanted) { entry in
                    do throws(Rule::Rule.Error) {
                        return .success(
                            try await Self.blocking { () throws(Rule::Rule.Error) in
                                let checkout = try Self.checkout(of: entry.name, at: entry.address, under: directory)
                                return try Rule::Rule.Composition.Member(checkout: checkout, scratch: Self.scratch(of: checkout, under: directory), cache: Self.manifests(under: directory))
                            }
                        )
                    } catch {
                        return .failure(.repository("cannot add \(entry.name), taken from its address by \(entry.users): \(error)"))
                    }
                }
                var missing: Swift.Set<Swift.String> = []
                for (entry, result) in zip(wanted, added) {
                    var member: Rule::Rule.Composition.Member
                    switch result {
                    case .success(let read): member = read

                    case .failure(let error):
                        guard leavesOut else { throw error }
                        missing.insert(entry.name)
                        continue
                    }
                    member.tested = Rule::Rule.Composition.Member.tested(member.name, without: untested, with: tested)
                    member.traited = !untraited.contains("\(member.name)")
                    member.forked = Rule::Rule.Repository.forked(at: "\(member.checkout.path)")
                    member.launched = !unlaunched.contains("\(member.name)")
                    members.append(member)
                    print("added: \(entry.name): the list does not name it; taken from its address by \(entry.users)")
                }
                guard !missing.isEmpty else { continue }
                let left = Reading.leaving(missing, among: members)
                guard !left.isEmpty else {
                    throw .repository("cannot add \(Reading.unreadable), and no repository of the list is the one that needs it")
                }
                for entry in left { print("left out: \(entry.member.name): \(entry.detail)") }
                unreadable += left
                let leaving = Swift.Set(left.map { "\($0.member.name)" })
                members.removeAll { leaving.contains("\($0.name)") }
            }
        }

        static let clones: Cardinal = 8

        static func checkouts(
            of repositories: [Swift.String],
            under directory: File.Directory
        ) async throws(Rule::Rule.Error) -> [File.Directory] {
            let read: [Swift.Result<File.Directory, Rule::Rule.Error>] = await Async.Fanout(jobs: clones).map(repositories) { repository in
                do throws(Rule::Rule.Error) {
                    return .success(try await blocking { () throws(Rule::Rule.Error) in try checkout(of: repository, under: directory) })
                } catch {
                    return .failure(error)
                }
            }
            var checkouts: [File.Directory] = []
            var stated: [Swift.String: Swift.String] = [:]
            for (repository, result) in zip(repositories, read) {
                switch result {
                case .success(let checkout):
                    if let first = stated["\(checkout.path)"] {
                        throw .configuration("\(repository) is given twice: as \(first) and as \(repository), both \(checkout.path)")
                    }
                    stated["\(checkout.path)"] = repository
                    checkouts.append(checkout)

                case .failure(let error): throw error
                }
            }
            return checkouts
        }

        static func manifests(under directory: File.Directory) -> File.Directory {
            directory[directory: File.Path.Component(unchecked: "manifests")]
        }

        static func scratch(of checkout: File.Directory, under directory: File.Directory) -> Swift.String {
            let name = "\(checkout.path)".split(separator: "/").last.map(Swift.String.init) ?? "package"
            return "\(directory.path)/scratch/\(name)"
        }

        static func blocking<Value: Sendable>(
            _ work: @escaping @Sendable () throws(Rule::Rule.Error) -> Value
        ) async throws(Rule::Rule.Error) -> Value {
            let executor = Thread::Thread.Executor()
            defer { executor.shutdown() }
            do throws(Either<Thread::Thread.Actor.Error, Rule::Rule.Error>) {
                return try await Thread::Thread.Actor(executor: executor).run { _ throws(Rule::Rule.Error) in try work() }
            } catch {
                switch error {
                case .left(let error): throw .process("the thread did not run the work: \(error)")
                case .right(let error): throw error
                }
            }
        }

        static func directory(_ text: Swift.String) throws(Rule::Rule.Error) -> File.Directory {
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

        static func isOriginal(_ checkout: Swift.String, for address: Swift.String?) -> Swift.Bool {
            guard let address, let wanted = Rule::Rule.Fork.Closure.Upstream(address), wanted.owner.lowercased() == Rule.forks else { return false }
            return original(at: checkout) != nil
        }

        static func original(at checkout: Swift.String) -> Rule::Rule.Repository.Slug? {
            do {
                let origin = try Rule::Rule.Repository.origin(try Git.Client().remote("origin", at: try path(checkout)))
                return origin.owner.lowercased() == Rule.forks ? nil : origin
            } catch {
                return nil
            }
        }

        static func originals(among members: [Rule::Rule.Composition.Member]) -> [Swift.String] {
            var users: [Swift.String: [Swift.String]] = [:]
            for member in members {
                for name in member.remotes(in: Rule.forks) { users[name, default: []].append("\(member.name)") }
            }
            return members.compactMap { member in
                guard let users = users["\(member.name)"], let original = original(at: "\(member.checkout.path)") else { return nil }
                return "\(member.name): \(member.checkout.path) is a checkout of \(original), and \(users.sorted().joined(separator: ", ")) "
                    + "takes \(Rule.forks)/\(member.name): one graph holds one of the two; give the fork's checkout"
            }
        }

        static func checkout(
            of repository: Swift.String,
            at address: Swift.String? = nil,
            under directory: File.Directory
        ) throws(Rule::Rule.Error)
            -> File.Directory
        {
            let stated = try path(repository)
            if File(stated).stat.isDirectory, !isOriginal(repository, for: address) {
                return File.Directory(try Rule.Application.Rename.resolved(repository))
            }
            guard !repository.contains("/"), !repository.hasPrefix(".") else {
                throw .configuration("\(repository) is neither a directory nor the name of a repository")
            }
            let name = "\(directory.path)/checkouts/\(repository)"
            let clone = try path(name)
            if isOriginal(name, for: address) { Rule.Application.Sweep.remove(name) }
            if File(clone).stat.isDirectory { return File.Directory(try Rule.Application.Rename.resolved(name)) }
            let address = address ?? "https://github.com/\(Rule.organization)/\(repository)"
            do throws(Git.Client.Error) {
                try Git.Client().clone(address, depth: 1 as Cardinal, to: clone)
            } catch {
                throw .repository("cannot clone \(address): \(error)")
            }
            return File.Directory(try Rule.Application.Rename.resolved(name))
        }

        static func path(_ text: Swift.String) throws(Rule::Rule.Error) -> File.Path {
            do throws(File.Path.Error) {
                return try File.Path(text)
            } catch {
                throw .filesystem("\(text) is not a path: \(error)")
            }
        }
    }

    extension Rule.Application.Compose {
        static func nodes(
            of members: [Rule::Rule.Composition.Member],
            in inventory: Rule::Rule.Inventory
        ) async throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Plan.Node] {
            let names = Swift.Set(members.map { "\($0.name)" })
            let counted: [Swift.Result<Swift.Int, Rule::Rule.Error>] = await Async.Fanout().map(members) { member in
                do throws(Rule::Rule.Error) {
                    return .success(try await blocking { () throws(Rule::Rule.Error) in try files(in: member) })
                } catch {
                    return .failure(error)
                }
            }
            var nodes: [Rule::Rule.Composition.Plan.Node] = []
            for (member, count) in zip(members, counted) {
                let files: Swift.Int
                switch count {
                case .success(let value): files = value
                case .failure(let error): throw error
                }
                nodes.append(
                    .init(
                        name: "\(member.name)",
                        kind: inventory["\(Rule.organization)/\(member.name)"]?.kind.flatMap(Rule::Rule.Kind.init(name:)),
                        files: files,
                        dependencies: member.dependencies.filter(names.contains).sorted()
                    )
                )
            }
            return nodes
        }

        private static func files(in member: Rule::Rule.Composition.Member) throws(Rule::Rule.Error) -> Swift.Int {
            var count = 0
            for directory in ["Sources", "Tests"] {
                let root = try path("\(member.checkout.path)/\(directory)")
                guard File(root).stat.isDirectory else { continue }
                do throws(File.Directory.Walk.Error) {
                    try File.Directory(root).walk.files { file in
                        if "\(file.path)".hasSuffix(".swift") { count += 1 }
                        return .continue
                    }
                } catch {
                    throw .filesystem("cannot list \(root): \(error)")
                }
            }
            return count
        }
    }

    extension Rule.Application.Compose {
        static var platformName: Swift.String {
            #if os(Linux)
                "linux"
            #elseif os(macOS)
                "macos"
            #elseif os(Windows)
                "windows"
            #else
                "unknown"
            #endif
        }

        func test(
            _ members: [Rule::Rule.Composition.Member],
            unreadable: [Reading.Unreadable] = [],
            in directory: File.Directory
        ) async throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Result] {
            let logs = try Self.logs(in: directory)
            let platform = platform.isEmpty ? Self.platformName : platform
            var results: [Swift.String: Rule::Rule.Composition.Result] = [:]
            func say(_ member: Rule::Rule.Composition.Member, _ state: Rule::Rule.Composition.Result.State, _ detail: Swift.String, tests: Swift.Int? = nil) {
                guard results["\(member.name)"] == nil, tested.isEmpty || tested.contains("\(member.name)") else { return }
                results["\(member.name)"] = .init(
                    name: member.name,
                    sha: Self.sha(of: member),
                    platform: platform,
                    state: state,
                    detail: detail,
                    tests: tests
                )
            }
            func ordered() -> [Rule::Rule.Composition.Result] {
                results.values.sorted { "\($0.name)" < "\($1.name)" }
            }
            for entry in unreadable { say(entry.member, .notrun, entry.detail) }
            let outcome = try await building(members, in: directory, logs: logs)
            let named = Dictionary(members.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            for verdict in outcome.verdicts {
                guard let member = named[verdict.member] else { continue }
                say(member, verdict.state, verdict.detail)
            }
            guard let composition = outcome.composition else { return ordered() }
            let seconds = timeout ?? 1800
            for member in composition.members where results["\(member.name)"] == nil {
                guard member.tested else {
                    say(member, .excepted, "--without-tests leaves its tests out")
                    continue
                }
                let modules = composition.modules(of: member)
                guard !modules.isEmpty else {
                    say(member, .green, "it builds; it has no tests")
                    continue
                }
                let run = try await tests(of: member, modules: modules, in: directory, log: "\(logs)/test-\(member.name).log", seconds: seconds)
                let count = Rule::Rule.Composition.Log.tests(in: run.text)
                switch run.status {
                case .exited(let code) where Rule::Rule.Composition.Log.passed(exit: code, run.text):
                    say(member, .green, Rule::Rule.Composition.Log.note("its tests pass", run.text), tests: count)

                case .signaled(signal: 9):
                    say(member, .red, "its tests did not end within \(seconds) s", tests: count)

                default:
                    let failure =
                        Rule::Rule.Sweep.Reason(log: run.text).text ?? Rule::Rule.Composition.Log.failure(in: run.text)
                        ?? "swift test ended with \(run.status): \(Rule::Rule.Composition.Log.unexplained(in: run.text))"
                    say(member, .red, "a test fails: \(failure)", tests: count)
                }
            }
            return ordered()
        }

        func built(
            _ members: [Rule::Rule.Composition.Member],
            unreadable: [Reading.Unreadable] = [],
            in directory: File.Directory
        ) async throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Result] {
            let logs = try Self.logs(in: directory)
            let platform = platform.isEmpty ? Self.platformName : platform
            let outcome = try await building(members, in: directory, logs: logs)
            var results: [Rule::Rule.Composition.Result] = []
            let verdicts = Dictionary(outcome.verdicts.map { ($0.member, $0) }, uniquingKeysWith: { first, _ in first })
            for member in members where tested.isEmpty || tested.contains("\(member.name)") {
                let verdict = verdicts[member.name]
                results.append(
                    .init(
                        name: member.name,
                        sha: Self.sha(of: member),
                        platform: platform,
                        state: verdict?.state ?? .green,
                        detail: verdict?.detail ?? "it builds; its tests were not run"
                    )
                )
            }
            if weighed, let composition = outcome.composition {
                let weights = Swift.Dictionary(uniqueKeysWithValues: outcome.weights.map { ($0.module, $0) })
                let lines = composition.members.map { member in
                    let modules = composition.weights(of: member, among: weights).map { weight in
                        JSON.object([("module", .string(weight.module)), ("milliseconds", .number(weight.milliseconds))])
                    }
                    return JSON.object([("name", .string("\(member.name)")), ("modules", .array(modules))]).serialize() + "\n"
                }
                try Self.write(lines.joined(), at: "\(directory.path)/compile.jsonl")
            }
            if let composition = outcome.composition {
                try Self.write(Self.declared(tests: composition), at: "\(directory.path)/tests.jsonl")
            }
            let crashes = outcome.crashes.sorted { $0.key < $1.key }.map { crash in
                JSON.object([("name", .string(crash.key)), ("detail", .string(crash.value))]).serialize() + "\n"
            }
            try Self.write(crashes.joined(), at: "\(directory.path)/crashes.jsonl")
            for entry in unreadable where tested.isEmpty || tested.contains("\(entry.member.name)") {
                results.append(
                    .init(
                        name: entry.member.name,
                        sha: Self.sha(of: entry.member),
                        platform: platform,
                        state: .notrun,
                        detail: entry.detail
                    )
                )
            }
            print("built in \(outcome.runs) runs of the build tool")
            return results.sorted { "\($0.name)" < "\($1.name)" }
        }

        static func declared(tests composition: Rule::Rule.Composition) -> Swift.String {
            composition.members.map { member in
                let modules = composition.modules(of: member).map { JSON.string($0) }
                return JSON.object([("name", .string("\(member.name)")), ("modules", .array(modules))]).serialize() + "\n"
            }
            .joined()
        }

        static func logs(in directory: File.Directory) throws(Rule::Rule.Error) -> Swift.String {
            let logs = "\(directory.path)/logs"
            let earlier = try path(logs)
            if File.System.Stat.exists(at: earlier) {
                do throws(File.System.Delete.Error) {
                    try File.System.Delete.delete(at: earlier, contents: true ? .deleted : .kept)
                } catch {
                    throw .filesystem("cannot remove the logs of an earlier run, \(logs): \(error)")
                }
            }
            try make(logs)
            return logs
        }

        private func tests(
            of member: Rule::Rule.Composition.Member,
            modules: [Swift.String],
            in directory: File.Directory,
            log: Swift.String,
            seconds: Swift.Int
        ) async throws(Rule::Rule.Error) -> (status: Process.Status, text: Swift.String) {
            #if os(macOS)
                let products = configuration == "release" ? "Release" : "Debug"
                let bundle = "\(directory.path)/.build/out/Products/\(products)/\(member.suite).xctest"
                if File(try Self.path(bundle)).stat.isDirectory {
                    return try await run(
                        ["/usr/bin/xcrun", "xctest", bundle],
                        shown: "xcrun xctest \(bundle)",
                        in: directory,
                        log: log,
                        timeout: .seconds(seconds)
                    )
                }
            #endif
            let modules = modules + [Rule::Rule.Composition.Member.module(of: member.suite)]
            return try await swift(
                ["test", "--skip-build"] + configurationArguments + ["--filter", "^(\(modules.joined(separator: "|")))\\."],
                in: directory,
                log: log,
                timeout: .seconds(seconds)
            )
        }

        var configurationArguments: [Swift.String] {
            configuration == "release" ? ["-c", "release", "-Xswiftc", "-enable-testing"] : ["-c", configuration]
        }

        var jobsArguments: [Swift.String] { jobs.map { ["--jobs", "\($0)"] } ?? [] }

        static func record(
            _ results: [Rule::Rule.Composition.Result],
            in directory: File.Directory,
            shown: (Rule::Rule.Composition.Result) -> Swift.Bool = { _ in true }
        ) throws(Rule::Rule.Error) {
            var lines = ""
            for result in results {
                lines += Rule::Rule.Composition.Result.serialize(result).serialize() + "\n"
                guard shown(result) else { continue }
                let tests = result.tests.map { ", \($0) tests" } ?? ""
                print("\(result.name): \(result.state.rawValue)\(tests): \(result.detail)")
            }
            try write(lines, at: "\(directory.path)/results.jsonl")
        }

        static func refuse(
            fetched directory: File.Directory,
            naming members: [Rule::Rule.Composition.Member]
        ) throws(Rule::Rule.Error) {
            let root = try path("\(directory.path)/.build/checkouts")
            guard File(root).stat.isDirectory else { return }
            let listed: [File.Directory.Entry]
            do throws(File.Directory.Contents.Error) {
                listed = try File.Directory.Contents.list(at: File.Directory(root))
            } catch {
                throw .filesystem("cannot list \(root): \(error)")
            }
            let names = Swift.Set(members.map { "\($0.name)" })
            var found: [Swift.String] = []
            for entry in listed {
                let name = Swift.String(lossy: entry.name)
                let manifest = try path("\(root)/\(name)/Package.swift")
                guard File.System.Stat.exists(at: manifest) else { continue }
                let named = Rule::Rule.Composition.repositories(
                    of: Rule.organizations,
                    namedIn: try Rule::Rule.Composition.text(at: manifest)
                ).intersection(names)
                if !named.isEmpty { found.append("\(name) (names \(named.sorted().joined(separator: ", ")))") }
            }
            guard found.isEmpty else {
                throw .configuration(
                    "a fetched package names a repository of the list by address, so the graph would not load: "
                        + found.sorted().joined(separator: "; ") + ". Add it to the list, or take it out of what depends on it"
                )
            }
        }

        func swift(
            _ arguments: [Swift.String],
            in directory: File.Directory,
            log: Swift.String,
            timeout: Swift.Duration? = nil,
            silence: Swift.Duration? = nil,
            watching: Swift.String = ""
        ) async throws(Rule::Rule.Error) -> (status: Process.Status, text: Swift.String) {
            #if os(Windows)
                let prefix = [Package.Manager.launcher, "/c", "swift"]
            #else
                let prefix = [Package.Manager.launcher, "swift"]
            #endif
            return try await run(
                prefix + arguments,
                shown: "swift \(arguments.joined(separator: " "))",
                in: directory,
                log: log,
                timeout: timeout,
                silence: silence,
                watching: watching
            )
        }

        func run(
            _ program: [Swift.String],
            shown: Swift.String,
            in directory: File.Directory,
            log: Swift.String,
            timeout: Swift.Duration? = nil,
            silence: Swift.Duration? = nil,
            watching: Swift.String = ""
        ) async throws(Rule::Rule.Error) -> (status: Process.Status, text: Swift.String) {
            let path = directory.path
            let command = "$ \(shown)\n"
            let environment = environment
            #if os(Windows)
                let output = try await Self.blocking { () throws(Rule::Rule.Error) -> Process.Output in
                    do throws(Process.Error) {
                        return try Process.Spawn.run(
                            .init(
                                executable: program[0],
                                arguments: [Swift.String](program.dropFirst()),
                                environment: environment,
                                stdout: .pipe,
                                stderr: .pipe,
                                directory: path,
                                timeout: timeout
                            )
                        )
                    } catch {
                        throw .process("cannot run \(shown): \(error)")
                    }
                }
                let text =
                    Swift.String(decoding: output.stdout ?? [], as: Swift.UTF8.self)
                    + Swift.String(decoding: output.stderr ?? [], as: Swift.UTF8.self)
                try Self.write("\(command)\(text)\n\(output.status)\n", at: log)
                return (output.status, text)
            #else
                try Self.write(command, at: log)
                let program = Self.unnested + program
                let total = timeout.map { "\($0.components.seconds)" } ?? "0"
                let arguments =
                    silence.map { ["-c", Self.watchdog, log, "\($0.components.seconds)", total, watching] + program }
                    ?? ["-c", "exec \"$@\" >> \"$0\" 2>&1", log] + program
                let limit = silence == nil ? timeout : timeout.map { $0 + .seconds(60) }
                let status = try await Self.blocking { () throws(Rule::Rule.Error) -> Process.Status in
                    do throws(Process.Error) {
                        return try Process.Spawn.run(
                            .init(
                                executable: "/bin/sh",
                                arguments: arguments,
                                environment: environment,
                                directory: path,
                                timeout: limit,
                                grace: .zero
                            )
                        ).status
                    } catch {
                        throw .process("cannot run \(shown): \(error)")
                    }
                }
                let written = try Rule::Rule.Composition.text(at: try Self.path(log))
                let text = Swift.String(written.dropFirst(command.count))
                try Self.write("\(written)\n\(status)\n", at: log)
                return (status, text)
            #endif
        }

        private var environment: [Swift.String: Swift.String]? {
            mirrors.map { Rule.Application.Sweep.Pinned.environment(naming: $0) }
        }

        static let silent = "rule: no output for "

        static let expired = "rule: time limit of "

        static func running(of log: Swift.String) -> Swift.String { "\(log).running" }

        static let unnested = ["/usr/bin/env", "-u", "_", "-u", "SHLVL"]

        static let watchdog = """
            s=$1; t=$2; w=$3; shift 3
            if command -v setsid > /dev/null; then setsid "$@" >> "$0" 2>&1 & else set -m; "$@" >> "$0" 2>&1 & set +m; fi
            p=$!
            below() {
              if [ -r /proc/self/stat ]; then
                for f in /proc/[0-9]*/stat; do
                  l=; read -r l 2>/dev/null < "$f"; [ -n "$l" ] || continue
                  i=${f%/stat}; l=${l##*") "}; l=${l#? }; echo "${i#/proc/} ${l%% *}"
                done
              else ps -A -o pid=,ppid=; fi |
                awk -v root="$p" '{ up[$1] = $2 }
                  END { for (q in up) { a = up[q]; for (n = 0; n < 64 && a > 1; n++) { if (a == root) { print q; break }; a = up[a] } } }'
            }
            commands() {
              for q in $d; do
                if [ -r "/proc/$q/cmdline" ]; then tr '\\0' ' ' < "/proc/$q/cmdline"; else ps -ww -o command= -p "$q"; fi
                echo
              done 2>/dev/null
            }
            streams() {
              commands | sed -n 's|.* --event-stream-output-path \\(.*/swiftpm-test-output-[^/]*\\)/event-stream-.*|\\1|p' | sort -u
            }
            record() {
              commands > "$0.running"
              [ -n "$w" ] && [ ! -s "$w" ] || return 0
              f=$(streams); [ -n "$f" ] || return 0
              printf '%s\\n' "$f" | while IFS= read -r g; do
                for e in "$g"/event-stream-*.jsonl; do cat "$e"; echo; done
              done > "$w" 2>/dev/null
            }
            stop() { kill -"$1" -"$p" 2>/dev/null; for q in $d; do kill -"$1" "$q" 2>/dev/null; done; }
            trap 'd=$(below); stop KILL; exit 143' TERM INT HUP
            seen=$(ls -lR "$0" ${w:+"$w"} 2>/dev/null | cksum); told=; quiet=0; all=0; tick=0
            while kill -0 "$p" 2>/dev/null; do
              sleep 1; all=$((all + 1)); tick=$((tick + 1))
              if [ "$t" -gt 0 ] && [ "$all" -ge "$t" ]; then
                printf '\\n%s%s s reached\\n' "rule: time limit of " "$t" >> "$0"
                d=$(below); record; stop KILL; kill -KILL $$
              fi
              [ "$tick" -lt 2 ] && continue
              tick=0
              now=$(ls -lR "$0" ${w:+"$w"} 2>/dev/null | cksum)
              if [ "$now" != "$seen" ]; then seen=$now; quiet=0; else
                more=
                if [ -n "$w" ]; then
                  d=$(below); more=$(streams | while IFS= read -r g; do ls -l "$g"; done 2>/dev/null | cksum)
                fi
                if [ "$more" = "$told" ]; then quiet=$((quiet + 2)); else told=$more; quiet=0; fi
              fi
              if [ "$quiet" -ge "$s" ]; then
                printf '\\n%s%s s\\n' "rule: no output for " "$quiet" >> "$0"
                d=$(below); record; stop TERM; sleep 5; stop KILL
                kill -KILL $$
              fi
            done
            wait "$p"
            """

        static func sha(of member: Rule::Rule.Composition.Member) -> Git::Git.Object.ID? {
            do throws(Git.Client.Error) {
                return try Git.Client().head(at: member.checkout.path)
            } catch {
                return nil
            }
        }

        static func make(_ text: Swift.String) throws(Rule::Rule.Error) {
            let directory = File.Directory(try path(text))
            do throws(File.System.Create.Directory.Error) {
                try directory.create.recursive()
            } catch {
                throw .filesystem("cannot create \(text): \(error)")
            }
        }

        static func write(_ text: Swift.String, at file: Swift.String) throws(Rule::Rule.Error) {
            let target = File(try path(file))
            do throws(File.System.Write.Atomic.Error) {
                try target.write.atomic(text)
            } catch {
                throw .filesystem("cannot write \(file): \(error)")
            }
        }
    }
#endif
