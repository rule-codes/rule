#if Command
    package import Command
    import Console
    import File_System
    import JSON
    import Process
    import Process_Current
    package import Rule
    import Rule_Reason
    import Rule_Trap

    extension Rule.Application {
        package struct Traps: Sendable, Command::Command.`Protocol` {
            package var again: Swift.Bool = false
            package var build: Swift.String
            package var reasons: Swift.String
            package var json: Swift.Bool

            package init(build: Swift.String = ".build", reasons: Swift.String = Rule::Rule.Reason.file, json: Swift.Bool = false) {
                self.build = build
                self.reasons = reasons
                self.json = json
            }
        }
    }

    extension Rule.Application.Traps {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "traps",
                abstract: "List each place where the package's own code can trap.",
                discussion: """
                    Run it in a package directory, on Linux (rule-codes/Issues#128). It is a trial: nothing decides \
                    on it. It builds the package for debug with every trait and reads the compiler's typed syntax \
                    tree of each module, the rule-codes dependencies included. A place is a force unwrap, try!, \
                    as!, fatalError, precondition, assert, an index, integer arithmetic or a conversion that can \
                    overflow, a range whose bounds can cross, a read of an unowned reference, a call to a function \
                    with a stated precondition (in another package: any function that can trap on what this call hands \
                    over), a write to a count or a buffer that the standard library checks when a closure returns, and \
                    code with no recorded precondition. A call is judged by reading the function again with the \
                    constants, the bounds, the types and the default arguments of that call. A call of a closure, of \
                    a protocol requirement or of a method a subclass overrides is no place by itself: the trap is listed where it is written, in the closure or in the \
                    conformance, in the package that holds it. It is a place where a generic function hands over a \
                    value of its own that the requirement may not accept, such as an index past the end; a function \
                    that hands on its own arguments unchanged passes the question on to its callers. A place is a \
                    finding when the source shows an input that reaches the trap: an argument, a value an initializer \
                    takes untested or a closure the caller gives, with no test of it before the place. A place that \
                    is shown neither to trap nor to be safe is listed apart as undecided. A place is left out when \
                    the source proves it cannot trap: by the guards, loop ranges and value ranges around it, by what \
                    a function it calls needs and gives, by what holds after every write of a stored property that \
                    only its module can write, or by the values every caller of an internal function hands on. A \
                    stored counter that starts at a literal and only moves by literal steps is left out too. A \
                    parameter of a function that is not public is an input only where a caller in the package hands on \
                    an untested input of its own; else the place is undecided. A value that a conformance of the caller gives has the bounds its protocol documents: a \
                    Collection's count is never negative, so a conformance that breaks this is no input, but \
                    underestimatedCount can be, since it is only said to be at most the number of elements. What the \
                    standard library itself does with such an estimate, as in Array(_:) or map of a sequence, is not \
                    listed. What is not read: the branches of #if that this platform \
                    does not compile, test targets, macro expansions and synthesized code. Exhausted memory and \
                    stack are not counted.

                    The digest of a place is made of its code, its declaration and what it calls. The claim of a \
                    reason is safe, or precondition: the declaration states what it needs, the place stays a finding \
                    and its callers then carry the precondition. --json prints one JSON object a place, with its list, \
                    one a reason that does not count, and at the end the number of reasons and the totals. The exit status \
                    is 0, or 2 when the package could not be measured.

                    \(Rule.Application.Reasons.help)
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.build,
                    name: .long(.literal("build")),
                    placeholder: "directory",
                    help: .init(abstract: "The build directory (default: .build); the build of this reading is under its folder traps.")
                )
                Command::Command.Option(
                    \.reasons,
                    name: .long(.literal("reasons")),
                    placeholder: "file",
                    help: .init(abstract: "The recorded reasons (default: \(Rule::Rule.Reason.file), when it is there).")
                )
                Command::Command.Flag(
                    \.again,
                    name: .long(.literal("again")),
                    help: .init(abstract: "Read the trees the last run kept, without building: the code has not changed.")
                )
                Command::Command.Flag(
                    \.json,
                    name: .long(.literal("json")),
                    help: .init(abstract: "Print one JSON object a place, and the totals.")
                )
            }
        }

        package mutating func run() async throws(Rule::Rule.Error) {
            do throws(Rule::Rule.Error) {
                try await listed()
            } catch {
                Console.Output.error("rule codes traps: \(error)\n")
                Process.Exit.normal(2)
            }
        }

        private func listed() async throws(Rule::Rule.Error) {
            let start = Swift.ContinuousClock.now
            let root = try Rule.Application.Test.Required.here(json: json).root
            let directory = "\(build.hasPrefix("/") ? build : "\(root)/\(build)")/traps"
            let log = "\(directory)/calls.log"
            if !again {
                for folder in ["out", "debug", "trees"] { Rule.Application.Sweep.remove("\(directory)/\(folder)") }
                let built = try await Rule.Application.Sweep.Lint.run([
                    "swift", "build", "--package-path", root, "--scratch-path", directory, "--enable-all-traits", "-v",
                ])
                guard built.code == 0 else {
                    throw .unmeasured("the package does not build:\n\(Rule.Application.Break.Trial.tail(built.out + built.err))")
                }
                try Rule.Application.Compose.make("\(directory)/trees")
                try Rule.Application.Compose.write(built.out + "\n" + built.err, at: log)
            }
            let invocations = Rule.Application.Traps.Invocation.read(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(log)))
            guard !invocations.isEmpty else { throw .unmeasured("the build printed no call of the compiler") }

            var reader = Rule::Rule.Trap.Listing.Reader()
            var lines = 0
            for invocation in invocations {
                guard let module = try await Self.module(invocation, root: root, directory: directory, again: again) else { continue }
                if module.own {
                    for file in module.files { lines += file.text.split(separator: "\n", omittingEmptySubsequences: false).count }
                }
                reader.add(module)
            }
            let recorded = try Rule.Application.Reasons.read(reasons, in: root, claims: Rule::Rule.Reason.Claim.traps)
            let listing = reader.listing(reasons: recorded)
            let judged = Rule::Rule.Reason.Judged(recorded, at: Swift.Set((listing.places + listing.undecided + listing.answered).map(\.place)))
            show(listing, judged, lines: lines, duration: Swift.ContinuousClock.now - start)
        }

        private static func module(
            _ invocation: Rule.Application.Traps.Invocation,
            root: Swift.String,
            directory: Swift.String,
            again: Swift.Bool
        ) async throws(Rule::Rule.Error) -> Rule::Rule.Trap.Module? {
            let list = invocation.program.first { $0.hasPrefix("@") && $0.hasSuffix(".SwiftFileList") }
            guard let list else { return nil }
            let sources = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(Swift.String(list.dropFirst())))
                .split(separator: "\n")
                .map { Rule.Application.Traps.Invocation.words($0).joined(separator: " ") }
            guard let first = sources.first, !first.contains("/checkouts/swift-") else { return nil }
            let own = sources.contains { $0.hasPrefix("\(root)/") && !$0.hasPrefix("\(root)/Tests/") && !$0.contains("/.build/") }
            var files: [(path: Path::Path, tree: Rule::Rule.Trap.Node, text: Swift.String)] = []
            var seen: Swift.Set<Swift.String> = []
            var order = sources
            var failure = ""
            let kept = "\(directory)/trees/\(invocation.module).json"
            var printed: [Swift.String] = []
            var every: [Swift.String] = []
            if again, File.System.Stat.exists(at: try Rule.Application.Compose.path(kept)) {
                printed = Rule.Application.Traps.Invocation.documents(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(kept)))
            }
            for document in printed {
                let tree = try Rule::Rule.Trap.Node.read(document)
                guard let path = tree.path?.description, !path.hasPrefix("\(directory)/out/"), seen.insert(path).inserted else { continue }
                files.append((try Rule.Application.Compose.path(Self.relative(path, to: root)), tree, try Rule.Application.Rename.text(at: Rule.Application.Compose.path(path))))
            }
            for attempt in 0..<2 where printed.isEmpty {
                var program = invocation.program
                if attempt > 0 {
                    let reordered = "\(directory)/\(invocation.module).files"
                    let lines = order.map { $0.replacing(" ", with: "\\ ") }.joined(separator: "\n")
                    try Rule.Application.Compose.write(lines, at: reordered)
                    program = program.map { $0 == list ? "@\(reordered)" : $0 }
                }
                let dumped = try await Rule.Application.Sweep.Lint.run(program)
                let documents = Rule.Application.Traps.Invocation.documents(dumped.out + "\n" + dumped.err)
                for document in documents {
                    let tree = try Rule::Rule.Trap.Node.read(document)
                    guard let path = tree.path?.description, !path.hasPrefix("\(directory)/out/"), seen.insert(path).inserted else { continue }
                    files.append((try Rule.Application.Compose.path(Self.relative(path, to: root)), tree, try Rule.Application.Rename.text(at: Rule.Application.Compose.path(path))))
                }
                every += documents
                try Rule.Application.Compose.write(every.joined(separator: "\n"), at: kept)
                if dumped.code == 0 { break }
                failure = Rule.Application.Break.Trial.tail(dumped.err.split(separator: "\n").filter { !$0.hasPrefix("{") }.joined(separator: "\n"))
                let missing = sources.filter { !seen.contains($0) }
                if missing.isEmpty { break }
                order = missing + sources.filter { seen.contains($0) }
            }
            let unread = sources.filter { !seen.contains($0) && !$0.hasPrefix("\(directory)/out/") }
            if files.isEmpty { throw .unmeasured("the compiler printed no tree of \(invocation.module):\n\(failure)") }
            if own, !unread.isEmpty {
                Console.Output.error("rule codes traps: not read, the compiler printed no tree: \(unread.joined(separator: ", "))\n")
            }
            return .init(name: invocation.module, own: own, files: files)
        }

        private static func relative(_ path: Swift.String, to root: Swift.String) -> Swift.String {
            path.hasPrefix("\(root)/") ? Swift.String(path.dropFirst(root.count + 1)) : path
        }

        private func show(
            _ listing: Rule::Rule.Trap.Listing,
            _ judged: Rule::Rule.Reason.Judged,
            lines: Swift.Int,
            duration: Swift.Duration
        ) {
            let listed = listing.places.map { ("finding", $0) } + listing.undecided.map { ("undecided", $0) }
            for (list, place) in listed {
                if json {
                    print(
                        JSON.object([
                            ("list", .string(list)), ("kind", .string(place.kind.rawValue)), ("file", .string(place.file.description)), ("line", .number(place.line)),
                            ("column", .number(place.column)), ("code", .string(place.code)), ("reason", .string(place.reason)),
                            ("place", .string(place.place.name)), ("digest", .string(place.place.digest.description)), ("recorded", .string(judged.said(at: place.place))),
                        ]).serialize()
                    )
                } else {
                    let code = place.code.split(separator: "\n").first ?? ""
                    print(
                        "\(list)\t\(place.kind.rawValue)\t\(place.file):\(place.line):\(place.column)\t\(code.prefix(80))\t\(place.reason)\t\(place.place.name)\t\(place.place.digest)\t\(judged.said(at: place.place))"
                    )
                }
            }
            for line in Rule.Application.Reasons.lines(judged, json: json) { print(line) }
            let thousandths = lines == 0 ? 0 : listing.places.count * 1000 / lines
            if json {
                print(
                    JSON.object([
                        ("findings", .number(listing.places.count)), ("undecided", .number(listing.undecided.count)), ("answered", .number(listing.answered.count)), ("lines", .number(lines)),
                        ("findings per 1000 lines", .number(thousandths)), ("milliseconds", .number(duration.milliseconds)),
                    ]).serialize()
                )
            } else {
                print(
                    "\(listing.places.count) findings in \(lines) lines, \(thousandths) per 1,000; \(listing.undecided.count) undecided; \(listing.answered.count) with a reason that counts; \(duration.components.seconds) s"
                )
            }
        }
    }
#endif
