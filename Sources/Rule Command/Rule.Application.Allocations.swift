public import Command
import Console
import File_System
import Object_Code
import Process
public import Rule_Model

extension Rule.Application {
    /// `rule codes allocations` — which Swift functions of a release build can reach a heap allocation, read from
    /// its object files.
    public struct Allocations: Sendable, Command::Command.`Protocol` {
        public var build: Swift.String
        public var lines: Swift.Bool
        public var all: Swift.Bool
        public var check: Swift.Bool
        public var count: Swift.Bool
        public var json: Swift.Bool

        public init(
            build: Swift.String = ".build",
            lines: Swift.Bool = false,
            all: Swift.Bool = false,
            check: Swift.Bool = false,
            count: Swift.Bool = false,
            json: Swift.Bool = false
        ) {
            self.build = build
            self.lines = lines
            self.all = all
            self.check = check
            self.count = count
            self.json = json
        }
    }
}

extension Rule.Application.Allocations {
    public static var configuration: Command::Command.Configuration {
        .init(
            name: "allocations",
            abstract: "Say which Swift functions of a release build can reach a heap allocation.",
            discussion: """
                Run it in a package directory after `swift build -c release` on macOS. It reads every arm64 \
                object file of the release build, the package's and its dependencies', so calls between packages \
                resolve, and builds nothing. For the package of the current directory it prints how many of its \
                Swift functions can allocate, how many reach code it cannot see, and how many have no allocation \
                call; --lines adds each function that can allocate with the source lines of those calls, and --all \
                prints the count of every package of the build. The verdicts are rule-codes/object-code's. The exit \
                status is 0, or 2 when the objects could not be read.

                --check is the no-allocations check of a package instead (rule-codes/Issues#113): it finds the \
                counted suites under Tests (a file guarded by `!DEBUG` that calls `Allocation.Count.measure`), \
                builds the tests in release, runs those suites with swift-testing's error backtraces off, and \
                passes when counted tests ran and every count held. Its exit status is 0 on a pass, 1 on a fail \
                (no counted suite, a failed build, a failed count, or no counted test ran) and 2 when it could not \
                run.

                --count counts from outside the package instead (rule-codes/Issues#113, Coen 21:20 UTC): it \
                reads the public declarations of each library target and writes, for each one it can call, a \
                counted test into a scratch package under <build>/allocations. Values are built from literals, \
                the standard library's types (strings, numbers, Bool, Void, optionals, arrays, sets, \
                dictionaries, ranges, Result), cases, static properties and public initializers; a generic \
                parameter is given a standard type that meets its requirements, and a parameter that takes a \
                function gets a closure that captures nothing. Hand-written counted calls under \
                Tests/Allocations/<target>, which the package's manifest does not name, are compiled into that \
                target's scratch test target: each is a file guarded by `#if (os(macOS) || os(Linux)) && !DEBUG` \
                that extends `Allocations` with tests calling `Self.record("Owner.name(label:)", expected: 0) { \
                Benchmark.consume(...) }`, and a call it names counts for that declaration. The scratch package \
                names this one by its GitHub URL, so it counts the pushed head, and nothing is written into this \
                package. A call is expected to make no allocation, or at most one when it returns a string or \
                collection, or a class instance. It builds the scratch package in release, takes out each \
                generated call the compiler refuses or whose run stops the process, runs it, and prints each \
                call's count as `held|over<TAB>call<TAB>count<TAB>expected`, then the public declarations not \
                counted, by reason; when the scratch package does not build it prints the compiler's messages. \
                --json prints instead one JSON object per line: one per call (target, call, count, expected, \
                verdict held or over, written generated or by hand), one per declaration not counted (target, \
                declaration, reason), and last the package's state (green, red or excepted) with its totals. The \
                state is excepted when the package has no public call, green when every public call was counted \
                and every count held, and red otherwise. The exit status is 0 when green or excepted, 1 when red, \
                and 2 when it could not run.
                """
        )
    }

    public static var schema: Command::Command.Schema.Definition<Self> {
        .init {
            Command::Command.Option(
                \.build,
                name: .long(.literal("build")),
                placeholder: "directory",
                help: .init(abstract: "The build directory (default: .build).")
            )
            Command::Command.Flag(
                \.lines,
                name: .long(.literal("lines")),
                help: .init(abstract: "List each function that can allocate, with the lines of its allocating calls.")
            )
            Command::Command.Flag(
                \.all,
                name: .long(.literal("all")),
                help: .init(abstract: "Print the count of every package of the build.")
            )
            Command::Command.Flag(
                \.check,
                name: .long(.literal("check")),
                help: .init(abstract: "Run the package's counted suites in a release build, and pass when every count held.")
            )
            Command::Command.Flag(
                \.count,
                name: .long(.literal("count")),
                help: .init(abstract: "Count the package's public calls from a scratch package outside it, in release.")
            )
            Command::Command.Flag(
                \.json,
                name: .long(.literal("json")),
                help: .init(abstract: "With --count, print one JSON object per call, per declaration not counted, and for the package.")
            )
        }
    }

    public mutating func run() async throws(Rule_Model::Rule.Error) {
        let code: Swift.Int32
        do throws(Rule_Model::Rule.Error) {
            if count {
                Process.Exit.normal(try await counted())
            }
            if check {
                let verdict = try await verdict()
                print(verdict.line)
                code = if case .pass = verdict { 0 } else { 1 }
                Process.Exit.normal(code)
            }
            try report()
            code = 0
        } catch {
            Console.Output.error("rule codes allocations: \(error)\n")
            code = 2
        }
        Process.Exit.normal(code)
    }

    private func report() throws(Rule_Model::Rule.Error) {
        let root: File.Path
        do throws(File.System.Canonical.Error) {
            root = try File.System.Canonical.resolve(".")
        } catch {
            throw .filesystem("cannot resolve the current directory: \(error)")
        }
        let package = "\(root)".split(separator: "/").last.map(Swift.String.init) ?? ""
        let objects = try Self.objects(under: "\(build)/out/Intermediates.noindex")
        guard !objects.isEmpty else {
            throw .configuration("no release object files under \(build)/out/Intermediates.noindex: run swift build -c release first")
        }
        let graph: Object.Code.Graph
        do throws(Object.Code.Error) {
            graph = try Object.Code.Graph(reading: objects)
        } catch {
            throw .filesystem("cannot read the object files: \(error)")
        }
        let verdicts = Object.Code.Allocation.verdicts(of: graph)
        var counts: [Swift.String: (functions: Swift.Int, allocate: Swift.Int, unknown: Swift.Int)] = [:]
        var listed: [(name: Swift.String, lines: [Swift.String])] = []
        for (function, verdict) in zip(graph.functions, verdicts) where Self.isOwnSwift(function.name) {
            let owner = Self.package(of: function.object)
            var count = counts[owner] ?? (0, 0, 0)
            count.functions += 1
            switch verdict {
            case .allocates(let calls):
                count.allocate += 1
                if owner == package {
                    let places = Swift.Set(calls.compactMap { call in call.line.map { Place(file: $0.file, line: $0.line) } })
                    listed.append((function.name, places.sorted().map { "\($0.file):\($0.line)" }))
                }

            case .unknown:
                count.unknown += 1

            case .clean:
                break
            }
            counts[owner] = count
        }
        let shown = all ? counts.keys.sorted() : [package]
        for name in shown {
            let count = counts[name] ?? (0, 0, 0)
            print(
                "\(name): \(count.allocate) of \(count.functions) Swift functions can allocate; \(count.unknown) unknown; "
                    + "\(count.functions - count.allocate - count.unknown) with no allocation call found"
            )
        }
        if lines {
            for function in listed.sorted(by: { $0.name < $1.name }) {
                print(function.name)
                for line in function.lines { print("    \(line)") }
            }
        }
    }

    /// A Swift function compiled from the package's own source: mangled, and not the standard library's.
    private static func isOwnSwift(_ name: Swift.String) -> Swift.Bool {
        guard name.hasPrefix("_$s"), !name.hasPrefix("_$ss") else { return false }
        return !name.hasPrefix("_$sS") || name.hasPrefix("_$sSo")
    }

    /// The package an object file was built for: the folder after `Intermediates.noindex`, without `.build`.
    private static func package(of object: Swift.String) -> Swift.String {
        let parts = object.split(separator: "/")
        guard let index = parts.firstIndex(of: "Intermediates.noindex"), index + 1 < parts.count else { return "" }
        let folder = parts[index + 1]
        return Swift.String(folder.hasSuffix(".build") ? folder.dropLast(6) : folder)
    }

    /// Every object file of a release configuration under `directory`, by path.
    private static func objects(under directory: Swift.String) throws(Rule_Model::Rule.Error) -> [(label: Swift.String, bytes: [Swift.UInt8])] {
        let root = try Rule.Application.Compose.path(directory)
        guard File(root).stat.isDirectory else { return [] }
        var paths: [File.Path] = []
        do throws(File.Directory.Walk.Error) {
            try File.Directory(root).walk.files { file in
                let path = "\(file.path)"
                if path.hasSuffix(".o"), path.contains("/Release/") { paths.append(file.path) }
                return .continue
            }
        } catch {
            throw .filesystem("cannot list \(root): \(error)")
        }
        var objects: [(label: Swift.String, bytes: [Swift.UInt8])] = []
        objects.reserveCapacity(paths.count)
        for path in paths.sorted(by: { "\($0)" < "\($1)" }) {
            do throws(Either<File.System.Read.Full.Error, Never>) {
                let bytes = try File(path).read.full { view in
                    var storage: [Swift.UInt8] = []
                    storage.reserveCapacity(view.count)
                    for index in view.indices { storage.append(Swift.UInt8(bitPattern: view[index])) }
                    return storage
                }
                objects.append(("\(path)", bytes))
            } catch {
                throw .filesystem("cannot read \(path): \(error)")
            }
        }
        return objects
    }
}
