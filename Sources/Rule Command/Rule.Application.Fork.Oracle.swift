#if Command
    package import Command
    import Console
    import Environment
    import File_System
    import Git
    import JSON
    import Package_Manager
    import Package_Manager_Model
    import Path
    import Process
    import Process_Current
    import Product_Macro
    package import Rule
    import Rule_Composition
    import Rule_Fork
    import Rule_Source_Workspace
    import Rule_Sweep

    extension Rule.Application.Fork {
        @Memberwise
        package struct Oracle: Sendable, Command::Command.`Protocol` {
            package var directories: [Swift.String] = []
            package var work: Swift.String = ""
            package var output: Swift.String = ""
            package var inventory: Swift.String = ""
            package var comparison: Swift.String = ""
            package var silence: Swift.Int = 600
        }
    }

    extension Rule.Application.Fork.Oracle {
        package static var configuration: Command::Command.Configuration {
            .init(
                name: "oracle",
                abstract: "Build and run the upstream's tests against the fork, and write each gap.",
                discussion: """
                    Each directory is the checkout of a fork (default: the current directory); the forks are checked \
                    in the order given, so name a fork after the forks it depends on. A fork's row in rule.codes' \
                    inventory, found by origin's address, names its upstream and the version it matches. The command \
                    clones the upstream at that version's tag into the work directory and writes a package there: the \
                    fork's manifests and links to the fork's files, with the upstream's Tests in the place of the \
                    fork's; a test target under Tests that the upstream has not stays beside them, and so does a folder of the fork's Tests \
                    that the upstream has not and that holds no source file, such as one of headers. Where the \
                    original's library does not compile on this platform, and census does not state that it does, the fork's own Tests stay \
                    in place, a failed test is judged against the README alone, and the output says so and shows each line in which the \
                    fork's test files are not the original's. A test target with a dot in its name gets the name of its module on Linux, \
                    where SwiftPM cannot run it otherwise. Where the upstream's manifest \
                    declares no test target, as where its tests are in an Xcode project, the fork's test targets whose sources the \
                    upstream holds under Tests are the original's. An upstream's test target may also be a folder beside Tests, such as BoxTests, or one in another folder, such as Box/Tests. Nothing in the fork's checkout is written. It builds the tests; each test file with a \
                    compiler's error is set aside and the rest is built again, round after round, until what is left \
                    compiles. A test file set aside that does not compile in the untouched original either is replaced by the fork's file \
                    of the same path, and the output shows the difference between the two. Then it runs the tests in parallel, so that XCTest writes its report too, and counts \
                    the upstream's tests and the fork's own that ran. A test that ends its process takes the tests that share the process \
                    with it: each test that is listed and has no result runs again apart from the rest, in halves, until the \
                    test that ends its process stands alone. It counts as a failed test, and every other test gives its result. A test that failed beside the others \
                    runs again alone, up to 50 of them: one that then fails too is a gap. \
                    One that passes alone is judged under the same load: the original's whole suite runs the same way, up to 3 times, \
                    and where the test fails there too it is named and is no gap. Where it never does, or the original does not run here, the fork's \
                    whole suite runs up to 3 times more: a test that fails again, or gives no result, is a gap, and one that does not is named with the counts of both \
                    sides and is no gap. Where the original runs, a test the fork fails again first runs together with the other tests that failed beside it, \
                    each in its own process, up to 10 rounds on the original and then as many on the fork: where the original fails it there too, it is named \
                    with both counts and is no gap. A performance test that failed for the spread of its times alone runs alone up to 3 times instead, and must pass once. \
                    The output has the error lines of every failed test. When tests fail alone too, it reads \
                    from census the tests that failed in the untouched original on this platform, at the baseline census states for the version the fork matches; a test on that \
                    list is named in the output and is no gap. Where census has no such list, or one cut short by a crash or a compiler's error, it runs the upstream's tests at its tag \
                    the same way, in a fresh clone, whose manifest gets the fork's test targets where the upstream's declares none, with the fork's file in the place of one that does not compile there; a test that fails there too is no gap. \
                    A run is ended when it has written no output and no test event for --silence seconds, or has taken an hour. The output \
                    then says that the time limit ended it and names the tests that had started and not ended. A hang of the Swift \
                    Testing half makes that half run once more one test at a time; it is no gap only when every test then runs and \
                    passes and the original's half hangs beside each other too. \
                    Where the original does not build with the versions its Package.resolved pins, it is laid and built once more without that file, \
                    and the output says so with the first error. A gap is a test target of the upstream that the \
                    fork's manifest does not declare, a compiler's error in a test file, a test case that fails, or a run that does \
                    not end. A file set aside in one round can break the files that use it, so a gap of a later round \
                    may follow from an earlier one; each gap says its round. The gaps are written as JSON Lines to \
                    --output (default: gaps.jsonl in the first fork's work directory), and the builds' and the run's output to \
                    logs in the work directory. An error in the fork's own files stops the command. The fork's README \
                    lists its accepted differences under a heading `## What differs from …`, one item each, that \
                    starts with the gap's kind and its subject in code: "- test `Suite.name`: reason" (a target's \
                    name, a test file or its directory, a test or its suite; `run` with any subject). An item whose subject \
                    is followed by "on Linux", "on macOS" or "on Windows", as in "- test `Suite.name` on Linux: reason", \
                    holds on that platform alone, for a test that fails only there: on another it accepts no gap and is \
                    no finding. A gap that an \
                    item lists is written with `listed`; an item of these kinds without a gap is a finding of kind \
                    `listed`; an item of no gap kind is written as `unchecked`. An input that the fork still sends to the \
                    upstream's engine, or to a framework the upstream used, because a rule.codes package cannot take it yet, \
                    is an item "- fallback `Module.name`: the input, and the issue" under the same heading. It is no gap and no \
                    accepted difference: it is written with the kind `fallback`, and a line says that the fork is not finished and \
                    names each such item. The issue is an open one of a rule.codes package, as owner/name#number or its URL; \
                    an item without one is a finding. The exit status is 0 when every gap \
                    is listed, every listed item has a gap and every fallback names its open issue, 1 otherwise, 2 when the oracle could not run.
                    """
            )
        }

        package static var schema: Command::Command.Schema.Definition<Self> {
            .init {
                Command::Command.Option(
                    \.work,
                    name: .long(.literal("work")),
                    placeholder: "directory",
                    help: .init(abstract: "Where each fork gets a directory for its upstream's clone and its package (default: under TMPDIR).")
                )
                Command::Command.Option(
                    \.output,
                    name: .long(.literal("output")),
                    placeholder: "file",
                    help: .init(abstract: "The file the gaps are written to, as JSON Lines.")
                )
                Command::Command.Option(
                    \.silence,
                    name: .long(.literal("silence")),
                    placeholder: "seconds",
                    help: .init(abstract: "End a test run that writes no output and no test event for this many seconds (default: 600).")
                )
                Command::Command.Option(
                    \.inventory,
                    name: .long(.literal("inventory")),
                    placeholder: "path",
                    help: .init(abstract: Rule.Inventory.help)
                )
                Command::Command.Option(
                    \.comparison,
                    name: .long(.literal("comparison")),
                    placeholder: "path",
                    help: .init(abstract: "A local copy of census's comparison of the fork with its original (default: fetched from rule.codes).")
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
            let code: Swift.Int32
            do throws(Rule::Rule.Error) {
                var lines = ""
                var file = output
                var failed = false
                for directory in directories.isEmpty ? ["."] : directories {
                    let checked = try await check(directory)
                    lines += checked.lines
                    if checked.failed { failed = true }
                    if file.isEmpty { file = "\(checked.work)/gaps.jsonl" }
                    try Rule.Application.Compose.write(lines, at: file)
                }
                print("rule codes fork oracle: the gaps are in \(file)")
                code = failed ? 1 : 0
            } catch {
                Console.Output.error("rule codes fork oracle: \(error)\n")
                code = 2
            }
            Process.Exit.normal(code)
        }
    }

    extension Rule.Application.Fork.Oracle {
        static let left: Swift.Set<Swift.String> = ["Tests", ".build", ".git", ".source", ".swiftpm", "Package.resolved"]

        static let rounds: Swift.Int = 40

        func check(
            _ directory: Swift.String
        ) async throws(Rule::Rule.Error) -> (lines: Swift.String, work: Swift.String, failed: Swift.Bool) {
            let (subject, checkout) = try await Rule.Application.Fork.subject(of: directory, inventory: inventory)
            let repository = subject.repository.description
            let revision = subject.revision.description
            let upstream = subject.upstream
            let matches = subject.matches
            let work = try Rule.Application.Fork.work(self.work, tool: "oracle", for: repository)
            let package = "\(work)/package"
            let clone = "\(work)/upstream"
            let logs = "\(work)/logs"
            let report = "\(work)/xunit.xml"
            let laid = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                for stale in [logs, "\(work)/originals", report, report.replacing(".xml", with: "-swift-testing.xml")] {
                    Rule.Application.Sweep.remove(stale)
                }
                try Rule.Application.Compose.make(logs)
                return try Self.lay("\(checkout)", with: upstream, at: matches, clone: clone, into: package)
            }
            var untouched = Untouched(
                upstream: upstream,
                version: matches,
                checkout: "\(checkout)",
                targets: laid.theirs,
                folders: laid.folders,
                directory: "\(work)/original",
                logs: logs,
                silence: silence
            )
            let compiles = await Rule.Application.Fork.compiles(repository, matching: matches, comparison: comparison)
            let uncompiled = compiles ? nil : try await untouched.uncompiled()
            var targets = laid
            if let uncompiled {
                print(
                    "the original does not compile on \(Rule.Application.Compose.platformName) (\(uncompiled)), "
                        + "so its tests are judged as the fork's own copies of them, not as the original's"
                )
                try await Self.compare(laid.folders, of: clone, with: "\(checkout)")
                targets = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                    try Self.lay("\(checkout)", as: laid, into: package)
                }
            }
            var gaps = Rule::Rule.Fork.Oracle.gaps(targets: targets.theirs, declared: targets.ours)
            let built = File.Directory(try Rule.Application.Compose.path(package))
            let roots = targets.roots(package: package, checkout: "\(checkout)", clone: clone)
            var compiled = try await Self.compile(built, at: package, roots: roots, tests: targets.folders, log: "\(logs)/build")
            var number = compiled.builds
            if uncompiled == nil, !compiled.aside.isEmpty, let theirs = await untouched.uncompiledTests() {
                let replaced = try await Self.replace(
                    compiled.aside,
                    uncompiled: theirs,
                    in: package,
                    from: "\(checkout)",
                    originals: "\(work)/originals"
                )
                if !replaced.isEmpty {
                    compiled = try await Self.compile(built, at: package, roots: roots, tests: targets.folders, log: "\(logs)/build-replaced")
                    number += compiled.builds
                }
            }
            gaps += compiled.gaps
            let aside = compiled.aside
            let run = try await Tested(in: built, report: report, logs: "\(logs)/", silence: silence)
            for failure in run.unpassed { Self.say(failure, in: run.texts) }
            let original = run.failures.isEmpty || uncompiled != nil ? nil : await original(of: repository, matching: matches)
            var failing = original?.failing ?? []
            if !run.failures.isEmpty, original == nil, uncompiled == nil { failing = await untouched.failing() }
            let unsteady = try await Self.loaded(run, in: package, against: &untouched, logs: logs, silence: silence)
            let alone = Rule::Rule.Fork.Oracle.Listing(tests: run.alone.tests.filter { !unsteady.tests.contains($0) })
            let failures = alone.unfailed(run.unpassed).map { Rule::Rule.Fork.Oracle.explained($0, in: run.texts) }
            let split = Rule::Rule.Fork.Oracle.gaps(failures: failures, failing: failing)
            let source = original == nil ? "" : " (census's list for \(Rule.Application.Compose.platformName))"
            gaps += split.fork
            for shared in split.upstream {
                print("test fails at \(upstream) \(matches) too\(source), so it is no gap of the fork: \(shared.symbol): \(shared.message)")
            }
            gaps += run.gaps
            for test in run.apart.ended { print("ends the process of the tests, so it ran apart: \(test.suite).\(test.name)") }
            var ended = false
            if case .exited(let code) = run.whole.status { ended = Rule::Rule.Composition.Log.passed(exit: code, run.whole.text) }
            if let names = run.whole.hung, run.whole.hang == nil {
                let hung = names.isEmpty ? "tests that cannot be told" : names.joined(separator: ", ")
                print("the Swift Testing half ran one test at a time, because with its tests beside each other these hung: \(hung)")
                var isShared = false
                if uncompiled == nil { isShared = await untouched.hangs() }
                if isShared {
                    print("the original's Swift Testing tests hang beside each other too, so it is no gap of the fork")
                } else {
                    gaps.append(.init(kind: .run, message: "these tests hang beside each other, where the original's do not: \(hung)"))
                }
            }
            if let hang = run.whole.hang {
                gaps.append(.init(kind: .run, message: hang.message))
            } else if failures.isEmpty, run.gaps.isEmpty, run.alone.tests.isEmpty, !ended {
                let line = Rule::Rule.Composition.Log.failure(in: run.whole.text) ?? "swift test ended \(run.whole.status) and reported no failed test"
                gaps.append(.init(kind: .run, message: line))
            }
            let accepted = Rule.Application.Fork.accepted(of: checkout)
            let review = accepted.review(gaps)
            for gap in gaps {
                let test = gap.kind == .test ? " \(gap.symbol):" : ""
                let place = gap.file.map { " \($0):\(gap.line):\(gap.column):" } ?? test
                let listed = review.accepted.contains(gap) ? " (listed in the README)" : ""
                print("\(gap.kind.rawValue)\(gap.round > 0 ? " (build \(gap.round))" : "")\(listed):\(place) \(gap.message)")
            }
            let readme = Rule.Application.Fork.lines(accepted, stale: review.stale, of: subject)
            let unfinished = try await Rule.Application.Fork.unfinished(accepted, of: subject, inventory: inventory, tool: "oracle")
            let theirs = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                var names = laid.theirs
                for folder in laid.folders.sorted() { names += try Self.classes(in: "\(clone)/\(folder)") }
                return names
            }
            let count = Rule::Rule.Fork.Oracle.Count(reports: run.reports, ended: run.apart.ended, upstream: theirs)
            print("the original's tests: \(run.listing.tally(of: theirs, reports: run.reports, ended: run.apart.ended, failures: failures, alone: alone))")
            let builds = "\(aside.count) test files set aside in \(number) builds"
            print(
                "rule codes fork oracle: \(repository)@\(revision.prefix(12)) against \(upstream) \(matches): "
                    + "\(builds), \(count.upstream) upstream tests and "
                    + "\(count.own) of the fork's own run, \(failures.count) failed, \(split.upstream.count) of them at the upstream's tag too, "
                    + "\(gaps.count) gaps, "
                    + "\(review.unlisted.count) not listed in the README, \(review.stale.count) listed without a gap, "
                    + "\(accepted.unchecked.count) README differences not checked"
            )
            let written = gaps.map { $0.json(of: subject, in: review).serialize() + "\n" }.joined()
            return (written + readme + unfinished.lines, work, !review.unlisted.isEmpty || !review.stale.isEmpty || unfinished.failed)
        }

        private func original(of repository: Swift.String, matching version: Swift.String) async -> Rule::Rule.Fork.Oracle.Original? {
            let platform = Rule.Application.Compose.platformName
            do throws(Rule::Rule.Error) {
                let json = try await Rule.Application.Fork.comparison(of: repository, matching: version, at: comparison)
                if let original = Rule::Rule.Fork.Oracle.Original(comparison: json, on: platform) { return original }
                print("rule codes fork oracle: census holds no complete list of the original's failing tests on \(platform), so the original's tests run here")
            } catch {
                print("rule codes fork oracle: \(error); the original's tests run here")
            }
            return nil
        }

        static func lay(
            _ checkout: Swift.String,
            with upstream: Swift.String,
            at version: Swift.String,
            clone: Swift.String,
            into package: Swift.String
        ) throws(Rule::Rule.Error) -> Laid {
            for stale in [package, clone] { Rule.Application.Sweep.remove(stale) }
            try Rule.Application.Compose.make(package)
            let theirs = try Self.lay(upstream, at: version, to: clone)
            let ours = try Self.tests(of: checkout)
            let beside = Swift.Set(theirs.map(\.directory).filter { !$0.hasPrefix("Tests/") && $0 != "Tests" })
            let parents = Swift.Set(beside.compactMap { $0.split(separator: "/").dropLast().first.map(Swift.String.init) })
            for folder in beside where !folder.contains("/") {
                try Rule::Rule.Composition.link(at: "\(package)/\(folder)", to: "\(clone)/\(folder)")
            }
            for folder in parents.sorted() {
                try Self.lay(folder, of: checkout, replacing: beside, from: clone, into: package)
            }
            let left = Self.left.union(beside).union(parents)
            for entry in try Rule.Application.Sweep.Graph.entries(of: checkout) where !left.contains(entry) {
                try Self.place(entry, of: checkout, into: package)
            }
            let own = ours.filter { $0.directory.hasPrefix("Tests/") && !theirs.map(\.name).contains($0.name) }.map(\.directory)
            let kept = try Self.lay(tests: "\(clone)/Tests", beside: own, of: checkout, into: "\(package)/Tests")
            try Self.undot(package)
            let originals = theirs.isEmpty ? try Self.tests(of: checkout, in: clone) : theirs.map(\.name)
            return Laid(theirs: originals, ours: ours.map(\.name), own: kept, beside: beside)
        }

        static func lay(
            _ checkout: Swift.String,
            as laid: Laid,
            into package: Swift.String
        ) throws(Rule::Rule.Error) -> Laid {
            Rule.Application.Sweep.remove(package)
            try Rule.Application.Compose.make(package)
            let tests = Swift.Set(laid.folders.map { folder in Swift.String(folder.prefix { $0 != "/" }) })
            let left = Self.left.union(tests)
            for entry in try Rule.Application.Sweep.Graph.entries(of: checkout) where !left.contains(entry) {
                try Self.place(entry, of: checkout, into: package)
            }
            for folder in tests.sorted() where File(try Rule.Application.Compose.path("\(checkout)/\(folder)")).stat.exists {
                try Self.mirror("\(checkout)/\(folder)", at: "\(package)/\(folder)")
            }
            try Self.undot(package)
            return Laid(theirs: laid.theirs, ours: laid.ours, own: [], beside: laid.beside)
        }

        private static func place(
            _ entry: Swift.String,
            of checkout: Swift.String,
            into package: Swift.String
        ) throws(Rule::Rule.Error) {
            if entry.hasPrefix("Package"), entry.hasSuffix(".swift") {
                let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(checkout)/\(entry)"))
                try Rule.Application.Compose.write(text, at: "\(package)/\(entry)")
            } else {
                try Rule::Rule.Composition.link(at: "\(package)/\(entry)", to: "\(checkout)/\(entry)")
            }
        }

        static func lay(
            _ upstream: Swift.String,
            at version: Swift.String,
            to clone: Swift.String,
            without aside: [Swift.String] = []
        ) throws(Rule::Rule.Error) -> [(name: Swift.String, directory: Swift.String)] {
            try Rule.Application.Fork.clone(upstream, at: version, to: clone)
            let targets = try Self.tests(of: clone)
            for target in targets {
                try Rule.Application.Compose.write(
                    "// rule codes fork oracle: this file keeps the target when every other file is set aside.\n",
                    at: "\(clone)/\(target.directory)/\(Self.keeper)"
                )
            }
            for file in aside { Rule.Application.Sweep.remove("\(clone)/\(file)") }
            try Self.undot(clone)
            return targets
        }

        static func undot(_ package: Swift.String) throws(Rule::Rule.Error) {
            let member = try Rule::Rule.Composition.Member(checkout: File.Directory(try Rule.Application.Compose.path(package)))
            guard member.manifest.targets.contains(where: { $0.kind == .test && "\($0.name)".contains(".") }) else { return }
            for manifest in member.manifests {
                let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(package)/\(manifest)"))
                try Rule.Application.Compose.write(text + Rule::Rule.Fork.Oracle.Adopted.undotted, at: "\(package)/\(manifest)")
            }
        }

        static func lay(
            _ folder: Swift.String,
            of checkout: Swift.String,
            replacing tests: Swift.Set<Swift.String>,
            from upstream: Swift.String,
            into package: Swift.String
        ) throws(Rule::Rule.Error) {
            try Rule.Application.Compose.make("\(package)/\(folder)")
            let replaced = Swift.Set(
                tests.filter { $0.hasPrefix("\(folder)/") }.compactMap {
                    $0.dropFirst(folder.count + 1).split(separator: "/").first.map(Swift.String.init)
                }
            )
            for entry in Rule.Application.Fork.Surface.entries(of: "\(checkout)/\(folder)") where !replaced.contains(entry) {
                try Rule::Rule.Composition.link(at: "\(package)/\(folder)/\(entry)", to: "\(checkout)/\(folder)/\(entry)")
            }
            for entry in replaced.sorted() {
                let path = "\(folder)/\(entry)"
                if tests.contains(path) {
                    try Rule::Rule.Composition.link(at: "\(package)/\(path)", to: "\(upstream)/\(path)")
                } else {
                    try Self.lay(path, of: checkout, replacing: tests, from: upstream, into: package)
                }
            }
        }

        static func lay(
            tests upstream: Swift.String,
            beside own: [Swift.String],
            of checkout: Swift.String,
            into tests: Swift.String
        ) throws(Rule::Rule.Error) -> [Swift.String] {
            try Rule.Application.Compose.make(tests)
            let theirs = Rule.Application.Fork.Surface.entries(of: upstream)
            for entry in theirs {
                try Self.share("\(upstream)/\(entry)", at: "\(tests)/\(entry)")
            }
            let kept = own.filter { directory in
                !theirs.contains(Swift.String(directory.dropFirst("Tests/".count)))
            }
            for directory in kept {
                try Rule::Rule.Composition.link(
                    at: "\(tests)/\(directory.dropFirst("Tests/".count))",
                    to: "\(checkout)/\(directory)"
                )
            }
            let targets = Swift.Set(kept.map { Swift.String($0.dropFirst("Tests/".count)) })
            try Self.support(tests, from: checkout, besides: targets.union(theirs))
            return kept
        }

        private static func support(
            _ tests: Swift.String,
            from checkout: Swift.String,
            besides held: Swift.Set<Swift.String>
        ) throws(Rule::Rule.Error) {
            for entry in Rule.Application.Fork.Surface.entries(of: "\(checkout)/Tests") where !held.contains(entry) {
                guard try Self.supports("\(checkout)/Tests/\(entry)") else { continue }
                try Self.share("\(checkout)/Tests/\(entry)", at: "\(tests)/\(entry)")
            }
        }

        static func adopt(
            _ names: [Swift.String],
            of checkout: Swift.String,
            into clone: Swift.String
        ) async throws(Rule::Rule.Error) {
            let dump = try await Rule.Application.Errors.Found.swift(["package", "dump-package"], in: checkout, isStamped: false)
            guard dump.code == 0 else { throw .process("swift package dump-package in \(checkout) exited with \(dump.code)") }
            let json: JSON
            do throws(JSON.Error) {
                json = try JSON.parse(Swift.String(dump.text.drop { $0 != "{" }))
            } catch {
                throw .process("swift package dump-package in \(checkout) wrote no JSON: \(error)")
            }
            try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                let member = try Rule::Rule.Composition.Member(checkout: File.Directory(try Rule.Application.Compose.path(clone)))
                let declared = member.manifest.targets.map { "\($0.name)" }
                let adopted = Rule::Rule.Fork.Oracle.Adopted(dump: json, named: names, beside: declared, on: Rule.Application.Compose.platformName)
                for manifest in member.manifests {
                    let text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(clone)/\(manifest)"))
                    try Rule.Application.Compose.write(text + adopted.text, at: "\(clone)/\(manifest)")
                }
                try Self.undot(clone)
                try Self.support("\(clone)/Tests", from: checkout, besides: Swift.Set(Rule.Application.Fork.Surface.entries(of: "\(clone)/Tests")))
            }
        }

        private static func mirror(_ source: Swift.String, at destination: Swift.String) throws(Rule::Rule.Error) {
            guard File(try Rule.Application.Compose.path(source)).stat.isDirectory else {
                return try Rule::Rule.Composition.link(at: "\(destination)", to: "\(source)")
            }
            try Rule.Application.Compose.make(destination)
            for entry in try Rule.Application.Sweep.Graph.entries(of: source) {
                try Self.mirror("\(source)/\(entry)", at: "\(destination)/\(entry)")
            }
        }

        private static func share(
            _ source: Swift.String,
            at destination: Swift.String
        ) throws(Rule::Rule.Error) {
            guard try Self.supports(source) else {
                return try Rule::Rule.Composition.link(at: "\(destination)", to: "\(source)")
            }
            try Rule.Application.Compose.make(destination)
            for entry in try Rule.Application.Sweep.Graph.entries(of: source) {
                try Self.share("\(source)/\(entry)", at: "\(destination)/\(entry)")
            }
        }

        static func compile(
            _ directory: File.Directory,
            at package: Swift.String,
            roots: [Swift.String: Swift.String],
            tests: Swift.Set<Swift.String>,
            options: [Swift.String] = [],
            replacements: Swift.String = "",
            log: Swift.String
        ) async throws(Rule::Rule.Error) -> (gaps: [Rule::Rule.Fork.Oracle.Gap], aside: [(file: Swift.String, text: Swift.String)], builds: Swift.Int) {
            var gaps: [Rule::Rule.Fork.Oracle.Gap] = []
            var aside: [(file: Swift.String, text: Swift.String)] = []
            var number = 0
            building: while true {
                number += 1
                guard number <= Self.rounds else {
                    throw .process("the tests still do not compile after \(Self.rounds) builds; see \(log)-*.log")
                }
                let build = try await Rule.Application.Compose().swift(["build", "--build-tests"] + options, in: directory, log: "\(log)-\(number).log")
                var succeeded = false
                if case .exited(code: 0) = build.status { succeeded = true }
                switch Rule::Rule.Fork.Oracle.Round(output: build.text, succeeded: succeeded, roots: roots, tests: tests, number: number) {
                case .compiled:
                    break building

                case .stopped(let line):
                    throw .process("build \(number) failed outside the upstream's tests: \(line); see \(log)-\(number).log")

                case .aside(let found, let files):
                    print("build \(number): \(found.count) errors, \(files.count) test files set aside")
                    gaps += found
                    let known = Swift.Set(aside.map(\.file))
                    aside += try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) in
                        try Self.set(files, aside: known, at: package, replacements: replacements)
                    }
                }
            }
            return (gaps, aside, number)
        }

        private static func set(
            _ files: [Swift.String],
            aside known: Swift.Set<Swift.String>,
            at package: Swift.String,
            replacements: Swift.String
        ) throws(Rule::Rule.Error) -> [(file: Swift.String, text: Swift.String)] {
            var aside: [(file: Swift.String, text: Swift.String)] = []
            for file in files {
                let place = "\(package)/\(file)"
                let isFirst = !known.contains(file)
                if isFirst { aside.append((file, try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(place)))) }
                if isFirst, !replacements.isEmpty, let text = Rule.Application.Fork.Surface.text("\(replacements)/\(file)") {
                    try Rule.Application.Compose.write(text, at: place)
                } else {
                    Rule.Application.Sweep.remove(place)
                }
            }
            return aside
        }

        static func classes(in directory: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
            let path = try Rule.Application.Compose.path(directory)
            guard File(path).stat.isDirectory else { return [] }
            var files: [Swift.String] = []
            do throws(File.Directory.Walk.Error) {
                try File.Directory(path).walk.files { file in
                    let name = "\(file.path)"
                    if [".m", ".mm"].contains(where: name.hasSuffix) { files.append(name) }
                    return .continue
                }
            } catch {
                throw .filesystem("cannot list \(directory): \(error)")
            }
            return files.sorted().flatMap { Rule::Rule.Fork.Oracle.Listing.classes(inObjectiveC: Rule.Application.Fork.Surface.text($0) ?? "") }
        }

        private static func supports(_ directory: Swift.String) throws(Rule::Rule.Error) -> Swift.Bool {
            let path = try Rule.Application.Compose.path(directory)
            guard File(path).stat.isDirectory else { return false }
            var sources = false
            do throws(File.Directory.Walk.Error) {
                try File.Directory(path).walk.files { file in
                    let name = "\(file.path)"
                    if [".swift", ".m", ".mm", ".c", ".cpp"].contains(where: name.hasSuffix) { sources = true }
                    return .continue
                }
            } catch {
                throw .filesystem("cannot list \(directory): \(error)")
            }
            return !sources
        }

        private static func tests(of checkout: Swift.String, in upstream: Swift.String) throws(Rule::Rule.Error) -> [Swift.String] {
            let member = try Rule::Rule.Composition.Member(checkout: File.Directory(try Rule.Application.Compose.path(checkout)))
            var names: [Swift.String] = []
            for target in member.manifest.targets where target.kind == .test {
                let directory = target.path?.string ?? "Tests/\(target.name)"
                guard directory == "Tests" || directory.hasPrefix("Tests/") else { continue }
                let parts = target.sources.map { sources in sources.map { "\(directory)/\($0)" } } ?? [directory]
                var held = true
                for part in parts where !File(try Rule.Application.Compose.path("\(upstream)/\(part)")).stat.exists {
                    held = false
                }
                if held { names.append("\(target.name)") }
            }
            return names
        }

        private static func tests(of checkout: Swift.String) throws(Rule::Rule.Error) -> [(name: Swift.String, directory: Swift.String)] {
            let member = try Rule::Rule.Composition.Member(checkout: File.Directory(try Rule.Application.Compose.path(checkout)))
            return member.manifest.targets.filter { $0.kind == .test }.map { target in
                (name: "\(target.name)", directory: target.path?.string ?? "Tests/\(target.name)")
            }
        }
    }
#endif
