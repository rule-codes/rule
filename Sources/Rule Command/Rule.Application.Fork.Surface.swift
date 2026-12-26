#if Command
    package import Command
    import Compiler
    import Compiler_Symbol_Graph
    import Console
    import File_System
    import Git
    import JSON
    import Package_Manager_Model
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Composition
    import Rule_Fork
    import Version

    extension Rule.Application.Fork {
        // UNFROZEN: the command will gain options.
        @Memberwise
        package struct Surface: Sendable, Command::Command.`Protocol` {
            package var directories: [Swift.String] = []
            package var work: Swift.String = ""
            package var output: Swift.String = ""
            package var inventory: Swift.String = ""
            package var tag: Swift.String = ""
        }
    }

    extension Rule.Application.Fork.Surface {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "surface",
                abstract: "Compare the fork's public API with its upstream's, and write each difference.",
                discussion: """
                    Each directory is the checkout of a fork (default: the current directory). A fork's row in \
                    rule.codes' inventory, found by origin's address, names its upstream and the version it matches. \
                    The command clones the upstream at that version's tag, or at --tag, into the work directory, and \
                    has the compiler write the symbol graphs of both packages (`swift package dump-symbol-graph`, public \
                    symbols, no synthesized members); the fork is built from a package of links in the work \
                    directory, so nothing in its checkout is written. Of a package with executable targets only what a \
                    user can import is built: its executables, build plugins and tests are left out. A graph holds what a module declares and what \
                    it re-exports. Symbols are matched by the compiler's identifier, which holds the module, the \
                    names and a function's types. A gap is an upstream symbol the fork lacks (missing); one it \
                    declares with another access, declaration or extension requirement, in another module, or \
                    deprecated, obsoleted, unavailable or renamed otherwise (different); an upstream conformance, inheritance or default implementation the fork \
                    lacks (relationship); or a symbol or relationship only the fork has (added). A stored `var` \
                    equals a property to get and set. An extension's requirement that its type declares \
                    itself is no requirement, so a member moved from the type into an extension is the same. An `async` function without `@concurrent` or \
                    `nonisolated(nonsending)` is compared as what its package's default makes it: the default is \
                    read from `Package.swift` as a whole (`NonisolatedNonsendingByDefault`), an instance member of an \
                    actor runs on it under either default, a member of a type with a global actor is not told apart, and where a re-exported function runs is not compared, \
                    since its own package's comparison judges it. A declaration marked `@_spi` is compared too: \
                    the dump leaves it out, so `swift symbolgraph-extract -include-spi-symbols` writes the SPI of each module \
                    the build makes importable, and the SPI symbols a package declares are added. It reads the module map of a C target \
                    only where the package's manifest has that target on this platform. An upstream SPI \
                    declaration the fork lacks, declares otherwise or without a relationship is a gap of its own \
                    kind (spi), named with its SPI group, read from the `@_spi` attribute in the source; SPI is API \
                    that the upstream's other packages use. The version that introduces a symbol, `@diagnose` and \
                    an attribute the graph does not print are not compared. On macOS the original is compared as it is at the minimum \
                    version of macOS the fork declares: a declaration that it obsoletes at or below that version, which \
                    the compiler refuses there in the original too, is not missing when the fork's graph lacks it. One line \
                    names each such declaration, with their count, to check the fork's README against. Where the original \
                    does not build with the versions its Package.resolved pins, that file is removed from the clone, the \
                    build is tried once more, and the output says so with the first error. The gaps are \
                    written as JSON Lines to --output (default: surface.jsonl in the first fork's work directory), \
                    each with the version the fork matches and the tag it was compared with. \
                    Each fork gets one line: its counts, or why it was not compared, with the first compiler error \
                    when a build failed; the other forks are still compared. The fork's README lists its accepted \
                    differences under a heading `## What differs from …`, one item each, that starts with the gap's \
                    kind and the symbol in code, with or without its module: "- missing `Box.value`: reason". For a \
                    module the fork leaves out, "- missing `Box.*`: reason" lists every gap of that kind in it. An \
                    item whose symbol is followed by "on Linux", "on macOS" or "on Windows", as in "- different \
                    `Box.value` on Linux: reason", holds on that platform alone, for a symbol that exists only there. A \
                    gap that an item lists is written with `listed`; an item of these kinds without a gap is a \
                    finding of kind `listed`; an item of no gap kind is written as `unchecked`. An input that the fork still sends to the \
                    upstream's engine, or to a framework the upstream used, because a rule.codes package cannot take it yet, \
                    is an item "- fallback `Module.name`: the input, and the issue" under the same heading. It is no gap and no \
                    accepted difference: it is written with the kind `fallback`, and a line says that the fork is not finished and \
                    names each such item. The issue is an open one of a rule.codes package, as owner/name#number or its URL; \
                    an item without one is a finding. The exit status is 0 \
                    when every gap that is missing, different, relationship or spi is listed, every listed item has a gap \
                    and every fallback names its open issue, 1 otherwise, 2 when a fork could not be compared. Where \
                    the original does not compile on this platform, and census does not state that it does, nothing is \
                    compared, the output says so, and only the fallbacks can fail the command.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.work,
                    name: .long(.literal("work")),
                    placeholder: "directory",
                    help: .init(abstract: "Where each fork gets a directory for its upstream's clone and the builds (default: under TMPDIR).")
                )
                Command::Command.Option(
                    \.output,
                    name: .long(.literal("output")),
                    placeholder: "file",
                    help: .init(abstract: "The file the gaps are written to, as JSON Lines.")
                )
                Command::Command.Option(
                    \.tag,
                    name: .long(.literal("tag")),
                    placeholder: "version",
                    help: .init(abstract: "The upstream's tag to compare with, such as a newer one (default: the version the fork matches).")
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "path",
                    help: .init(abstract: Rule.Inventory.help)
                )
                Command::Command.Positional<Self, Swift.String>.Many(
                    \.directories,
                    name: "directories",
                    placeholder: "directory",
                    arity: .atLeast(0),
                    help: .init(abstract: "A fork's checkout (default: the current directory).")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            var lines = ""
            var file = output
            var written = false
            var failed = false
            var unmeasured = false
            for directory in directories.isEmpty ? ["."] : directories {
                do throws(Rule::Rule.Error) {
                    let checked = try await check(directory)
                    lines += checked.lines
                    if checked.failed { failed = true }
                    if file.isEmpty { file = "\(checked.work)/surface.jsonl" }
                    try Rule.Application.Compose.write(lines, at: file)
                    written = true
                } catch {
                    print(Rule::Rule.Fork.Surface.line(unmeasured: directory, reason: "\(error)"))
                    unmeasured = true
                }
            }
            if written { print("rule codes fork surface: the gaps are in \(file)") }
            Process.Exit.normal(unmeasured ? 2 : failed ? 1 : 0)
        }
    }

    extension Rule.Application.Fork.Surface {
        static let left: Swift.Set<Swift.String> = [".build", ".git", ".source", ".swiftpm", "Package.resolved"]

        static let dump = ["dump-symbol-graph", "--minimum-access-level", "public", "--skip-synthesized-members"]

        func check(_ directory: Swift.String) async throws(Rule::Rule.Error) -> (lines: Swift.String, work: Swift.String, failed: Swift.Bool) {
            let (found, checkout) = try await Rule.Application.Fork.subject(of: directory, inventory: inventory)
            var compared = found
            if !tag.isEmpty { compared.tag = tag }
            let subject = compared
            let work = try Rule.Application.Fork.work(self.work, tool: "surface", for: subject.repository.description)
            let package = "\(work)/package"
            let clone = "\(work)/upstream"
            let logs = "\(work)/logs"
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                for stale in [package, clone, logs] { Rule.Application.Sweep.remove(stale) }
                try Rule.Application.Compose.make(package)
                try Rule.Application.Compose.make(logs)
                try Rule.Application.Fork.clone(subject.upstream, at: subject.tag, to: clone)
                for entry in try Rule.Application.Sweep.Graph.entries(of: clone) where entry.hasPrefix("Package") && entry.hasSuffix(".swift") {
                    let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(clone)/\(entry)"))
                    try Rule.Application.Compose.write(Rule::Rule.Fork.Surface.importable(manifest: text), at: "\(clone)/\(entry)")
                }
                for entry in try Rule.Application.Sweep.Graph.entries(of: checkout) where !Self.left.contains(entry) {
                    if entry.hasPrefix("Package"), entry.hasSuffix(".swift") {
                        let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(checkout)/\(entry)"))
                        try Rule.Application.Compose.write(Rule::Rule.Fork.Surface.importable(manifest: text), at: "\(package)/\(entry)")
                    } else {
                        try Rule::Rule.Composition.link(at: "\(package)/\(entry)", to: "\(checkout)/\(entry)")
                    }
                }
            }
            var sides = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                (upstream: try Self.side(of: clone, roots: [clone]), fork: try Self.side(of: package, roots: [package, checkout]))
            }
            let theirs: [Compiler.Symbol.Graph]
            do throws(Rule::Rule.Error) {
                theirs = try await original(at: clone, side: sides.upstream, logs: logs)
            } catch {
                guard !(await Rule.Application.Fork.compiles(subject.repository.description, matching: subject.matches, comparison: "")),
                    let uncompiled = try await Rule.Application.Fork.uncompiled(clone, log: "\(logs)/original.log")
                else { throw error }
                return try await uncompared(subject, of: checkout, work: work, reason: uncompiled)
            }
            let ours = try await graphs(of: package, named: "fork", side: sides.fork, logs: logs)
            sides.upstream.groups = Rule::Rule.Fork.Surface.groups(of: theirs, text: Self.text)
            sides.fork.groups = Rule::Rule.Fork.Surface.groups(of: ours, text: Self.text)
            let version = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in try Self.minimum(of: package) }
            let offered = version.map { Rule::Rule.Fork.Surface.Offered(of: theirs, beside: ours, at: $0) }
            if let line = offered?.line { print("rule codes fork surface: \(subject.repository): \(line)") }
            let gaps = Rule::Rule.Fork.Surface.gaps(upstream: offered?.graphs ?? theirs, fork: ours, sides: sides)
            var counts: [Rule::Rule.Fork.Surface.Gap.Kind: Swift.Int] = [:]
            for gap in gaps { counts[gap.kind, default: 0] += 1 }
            let symbols = Swift.Set(theirs.flatMap { $0.symbols.filter { !$0.isSynthesized }.map(\.identifier) }).count
            print(
                "rule codes fork surface: \(subject.repository)@\(subject.revision.description.prefix(12)) against \(subject.upstream) "
                    + "\(subject.tag): \(symbols) upstream symbols, \(counts[.missing] ?? 0) missing, "
                    + "\(counts[.different] ?? 0) different, \(counts[.relationship] ?? 0) relationships missing, "
                    + "\(counts[.added] ?? 0) added, \(counts[.spi] ?? 0) SPI"
            )
            let accepted = Rule.Application.Fork.accepted(of: checkout)
            let review = accepted.review(gaps)
            let readme = Rule.Application.Fork.lines(accepted, stale: review.stale, of: subject)
            let unfinished = try await Rule.Application.Fork.unfinished(accepted, of: subject, inventory: inventory, tool: "surface")
            print(
                "rule codes fork surface: \(subject.repository): \(review.unlisted.count) gaps not listed in the README, "
                    + "\(review.stale.count) listed without a gap, \(accepted.unchecked.count) README differences not checked"
            )
            let failed = review.unlisted.contains { $0.kind != .added } || !review.stale.isEmpty || unfinished.failed
            let written = gaps.map { $0.json(of: subject, in: review).serialize() + "\n" }.joined()
            return (written + readme + unfinished.lines, work, failed)
        }

        private func uncompared(
            _ subject: Rule::Rule.Fork.Oracle.Subject,
            of checkout: Swift.String,
            work: Swift.String,
            reason: Swift.String
        ) async throws(Rule::Rule.Error) -> (lines: Swift.String, work: Swift.String, failed: Swift.Bool) {
            print(
                "rule codes fork surface: \(subject.repository)@\(subject.revision.description.prefix(12)) not compared on "
                    + "\(Rule.Application.Compose.platformName): the original does not compile there (\(reason))"
            )
            let accepted = Rule.Application.Fork.accepted(of: checkout)
            let unfinished = try await Rule.Application.Fork.unfinished(accepted, of: subject, inventory: inventory, tool: "surface")
            return (unfinished.lines, work, unfinished.failed)
        }

        static func side(of directory: Swift.String, roots: [Swift.String]) throws(Rule::Rule.Error) -> Rule::Rule.Fork.Surface.Side {
            let manifest = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(directory)/Package.swift"))
            return Rule::Rule.Fork.Surface.Side(
                nonsending: manifest.contains("enableUpcomingFeature(\"NonisolatedNonsendingByDefault\")"),
                concise: Rule::Rule.Fork.Surface.Side.concise(manifest: manifest),
                roots: roots
            )
        }

        static func minimum(of package: Swift.String) throws(Rule::Rule.Error) -> Version::Version.Tools? {
            guard Rule.Application.Compose.platformName == "macos" else { return nil }
            let member = try Rule::Rule.Composition.Member(checkout: File.Directory(try Rule.Application.Compose.path(package)))
            return member.manifest.platforms?.first { $0.platform == .macOS }?.version
        }

        static func text(_ path: Swift.String) -> Swift.String? {
            do throws(Rule::Rule.Error) {
                return try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(path))
            } catch {
                return nil
            }
        }

        static func entries(of directory: Swift.String) -> [Swift.String] {
            do throws(Rule::Rule.Error) {
                return try Rule.Application.Sweep.Graph.entries(of: directory)
            } catch {
                return []
            }
        }

        static let extract = ["symbolgraph-extract", "-include-spi-symbols", "-minimum-access-level", "public", "-skip-synthesized-members"]

        static func sdk(in directory: File.Directory, logs: Swift.String) async throws(Rule::Rule.Error) -> [Swift.String] {
            #if os(macOS)
                func shown(_ question: Swift.String) async throws(Rule::Rule.Error) -> Swift.String {
                    let program = ["/usr/bin/xcrun", "--sdk", "macosx", question]
                    let log = "\(logs)/xcrun\(question).log"
                    let run = try await Rule.Application.Compose().run(program, shown: program.joined(separator: " "), in: directory, log: log)
                    guard case .exited(code: 0) = run.status, let line = run.text.split(separator: "\n").last else {
                        throw .process("xcrun \(question) gave no answer; see \(log)")
                    }
                    return Swift.String(line)
                }
                #if arch(arm64)
                    let architecture = "arm64"
                #else
                    let architecture = "x86_64"
                #endif
                let sdk = try await shown("--show-sdk-path")
                let version = try await shown("--show-sdk-version")
                let platform = try await shown("--show-sdk-platform-path")
                return [
                    "-sdk", sdk, "-target", "\(architecture)-apple-macosx\(version)",
                    "-F", "\(platform)/Developer/Library/Frameworks", "-I", "\(platform)/Developer/usr/lib",
                ]
            #else
                return []
            #endif
        }

        static func products(in build: Swift.String) -> [Swift.String] {
            let products = "\(build)/out/Products"
            do throws(Rule::Rule.Error) {
                let entries = try Rule.Application.Sweep.Graph.entries(of: products)
                return entries.filter { $0.hasPrefix("Debug") }.sorted().map { "\(products)/\($0)" }
            } catch {
                return ["\(build)/debug/Modules", "\(build)/debug"]
            }
        }

        static func packages(of directory: Swift.String, build: Swift.String) -> [Swift.String] {
            [directory] + Self.entries(of: "\(build)/checkouts").sorted().map { "\(build)/checkouts/\($0)" }
        }

        static func maps(of package: Swift.String) -> [Swift.String] {
            func entries(_ path: Swift.String) -> [Swift.String] {
                Self.entries(of: path).sorted().map { "\(path)/\($0)" }
            }
            return (entries("\(package)/Sources") + entries(package))
                .flatMap { entries($0) + entries("\($0)/include") }
                .filter { $0.hasSuffix("/module.modulemap") }
        }

        static func targets(of directory: Swift.String, build: Swift.String) async throws(Rule::Rule.Error) -> [Swift.String: [Swift.String]] {
            var targets: [Swift.String: [Swift.String]] = [:]
            for package in Self.packages(of: directory, build: build) where !Self.maps(of: package).isEmpty {
                let described = try await Rule.Application.Sweep.Lint.run(
                    ["swift", "package", "--package-path", package, "--scratch-path", "\(build)/described", "describe", "--type", "json"]
                )
                if described.code == 0 { targets[package] = Self.paths(described: described.out) }
            }
            return targets
        }

        static func paths(described: Swift.String) -> [Swift.String]? {
            do throws(JSON.Error) {
                return try JSON.parse(described)["targets"].array?.map { Swift.String($0["path"]) }
            } catch {
                return nil
            }
        }

        static func clang(of directory: Swift.String, build: Swift.String, targets: [Swift.String: [Swift.String]]) -> [Swift.String] {
            var maps = Self.packages(of: directory, build: build).flatMap { package in
                Self.maps(of: package).filter { map in
                    guard let paths = targets[package] else { return true }
                    return paths.contains { ["", "."].contains($0) || map.hasPrefix("\(package)/\($0)/") }
                }
            }
            let includes = maps.map { Swift.String($0.dropLast("/module.modulemap".count)) }
            let intermediates = "\(build)/out/Intermediates.noindex"
            for generated in Self.entries(of: intermediates).sorted() where generated.hasPrefix("GeneratedModuleMaps") {
                maps += Self.entries(of: "\(intermediates)/\(generated)").sorted()
                    .filter { $0.hasSuffix(".modulemap") }
                    .map { "\(intermediates)/\(generated)/\($0)" }
            }
            return maps.flatMap { ["-Xcc", "-fmodule-map-file=\($0)"] } + includes.flatMap { ["-Xcc", "-I\($0)"] }
        }

        private func original(
            at clone: Swift.String,
            side: Rule::Rule.Fork.Surface.Side,
            logs: Swift.String
        ) async throws(Rule::Rule.Error) -> [Compiler.Symbol.Graph] {
            var pins = try Rule.Application.Fork.Pins(of: clone)
            do throws(Rule::Rule.Error) {
                return try await graphs(of: clone, named: "upstream", side: side, logs: logs)
            } catch {
                guard pins == .kept else { throw error }
                pins.remove(from: clone, after: "\(error)")
                let logs = "\(logs)/unpinned"
                try Rule.Application.Compose.make(logs)
                return try await graphs(of: clone, named: "upstream", side: side, logs: logs)
            }
        }

        private func graphs(
            of directory: Swift.String,
            named name: Swift.String,
            side: Rule::Rule.Fork.Surface.Side,
            logs: Swift.String
        ) async throws(Rule::Rule.Error) -> [Compiler.Symbol.Graph] {
            let dumped = try await graphs(of: directory, named: name, logs: logs)
            let written = "\(logs)/\(name)-spi"
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in try Rule.Application.Compose.make(written) }
            let products = Self.products(in: "\(directory)/.build")
            let build = "\(directory)/.build"
            let targets = try await Self.targets(of: directory, build: build)
            let includes = products.flatMap { ["-I", $0] } + Self.clang(of: directory, build: build, targets: targets)
            let importable = Swift.Set(products.flatMap { Self.entries(of: $0) })
            let sdk = try await Self.sdk(in: File.Directory(try Rule.Application.Compose.path(directory)), logs: logs)
            for module in Swift.Set(dumped.map(\.module)).sorted() where importable.contains("\(module).swiftmodule") {
                let log = "\(logs)/\(name)-spi-\(module).log"
                let run = try await Rule.Application.Compose().swift(
                    Self.extract + ["-module-name", module, "-output-dir", written] + sdk + includes,
                    in: File.Directory(try Rule.Application.Compose.path(directory)),
                    log: log,
                    timeout: .seconds(600)
                )
                guard case .exited(code: 0) = run.status else {
                    let cause = Rule::Rule.Fork.Surface.cause(in: run.text)
                    throw .process("the compiler wrote no SPI symbol graph of the \(name)'s \(module)\(cause.isEmpty ? "" : " (\(cause))"); see \(log)")
                }
            }
            return dumped + Rule::Rule.Fork.Surface.spi(of: try await Self.read(written), on: side)
        }

        private func graphs(
            of directory: Swift.String,
            named name: Swift.String,
            logs: Swift.String
        ) async throws(Rule::Rule.Error) -> [Compiler.Symbol.Graph] {
            let log = "\(logs)/\(name).log"
            let run = try await Rule.Application.Compose().swift(
                ["package"] + Self.dump,
                in: File.Directory(try Rule.Application.Compose.path(directory)),
                log: log,
                timeout: .seconds(3600)
            )
            guard case .exited(code: 0) = run.status else {
                let cause = Rule::Rule.Fork.Surface.cause(in: run.text)
                throw .process("the compiler wrote no symbol graphs of the \(name)\(cause.isEmpty ? "" : " (\(cause))"); see \(log)")
            }
            let marker = "Files written to "
            guard let line = run.text.split(separator: "\n").last(where: { $0.hasPrefix(marker) }) else {
                throw .process("the output of the \(name)'s dump names no directory; see \(log)")
            }
            return try await Self.read(Swift.String(line.dropFirst(marker.count)))
        }

        static func read(_ written: Swift.String) async throws(Rule::Rule.Error) -> [Compiler.Symbol.Graph] {
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                var graphs: [Compiler.Symbol.Graph] = []
                for entry in try Rule.Application.Sweep.Graph.entries(of: written).sorted() where entry.hasSuffix(".symbols.json") {
                    let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(written)/\(entry)"))
                    do throws(Compiler.Symbol.Graph.Error) {
                        graphs.append(try Compiler.Symbol.Graph(parsing: Swift.Array(text.utf8)))
                    } catch {
                        throw .process("cannot read the symbol graph \(written)/\(entry): \(error)")
                    }
                }
                return graphs
            }
        }
    }
#endif
