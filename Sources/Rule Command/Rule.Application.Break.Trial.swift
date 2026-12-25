#if Command
    import Async_Fanout
    import Console
    import File_System
    import JSON
    import Rule
    import Rule_Break
    import Rule_Counted
    import Rule_Coverage
    import Rule_Limits

    extension Rule.Application.Break {
        struct Trial {
            let root: Swift.String
            let build: Swift.String
            let bodies: Swift.Bool
            let manifest: Swift.String
            let sources: [Swift.String: Swift.String]
            let libraries: [Rule::Rule.Coverage.Export.Library]
            var exported: Swift.Bool = false
            var changes: Rule::Rule.Break.Changes? = nil
        }
    }

    extension Rule.Application.Break.Trial {
        typealias Regions = (all: [Rule::Rule.Coverage.Region], unrun: [Rule::Rule.Coverage.Region], processor: Swift.Duration)
        typealias Runner = (path: Swift.String, place: Swift.String, skipped: [Rule::Rule.Limits.Test])

        init(root: Swift.String, build: Swift.String, bodies: Swift.Bool, exported: Swift.Bool = false) throws(Rule::Rule.Error) {
            let text = try Rule.Application.Rename.text(at: Rule.Application.Compose.path("\(root)/Package.swift"))
            let targets = Rule::Rule.Counted.Manifest(text).libraries
            var sources: [Swift.String: Swift.String] = [:]
            for target in targets {
                for file in try Rule.Application.Allocations.swiftFiles(under: "\(root)/\(target.path)") {
                    let relative = Swift.String(file.dropFirst(root.count + 1))
                    guard !Rule::Rule.Coverage.Function.generated(relative) else { continue }
                    sources[relative] = try Rule.Application.Rename.text(at: Rule.Application.Compose.path(file))
                }
            }
            self.init(
                root: root,
                build: build,
                bodies: bodies,
                manifest: text,
                sources: sources,
                libraries: targets.map { (target: $0.target, directory: "\(root)/\($0.path)") }
            )
            self.exported = exported
        }

        func changes(since commit: Swift.String) async throws(Rule::Rule.Error) -> Rule::Rule.Break.Changes {
            let diff = try await Rule.Application.Sweep.Lint.run([
                "git", "-C", root, "-c", "core.quotepath=false", "diff", "--merge-base", "--no-color", "--no-ext-diff", "--relative", "-U0",
                commit, "--", ".",
            ])
            guard diff.code == 0 else { throw .unmeasured("cannot compare the checkout with \(commit): \(diff.err)") }
            let untracked = try await Rule.Application.Sweep.Lint.run([
                "git", "-C", root, "-c", "core.quotepath=false", "ls-files", "--others", "--exclude-standard", "--", ".",
            ])
            guard untracked.code == 0 else { throw .unmeasured("cannot list the new files: \(untracked.err)") }
            return .init(diff: diff.out, untracked: untracked.out.split(separator: "\n").map(Swift.String.init))
        }

        func narrowed(_ regions: Regions) -> Regions {
            guard let changes else { return regions }
            let unrun = regions.unrun.filter { changes.holds($0.file, $0.start.line, through: $0.end.line) }
            return (regions.all, unrun, regions.processor)
        }

        func regions() async throws(Rule::Rule.Error) -> Regions {
            let (exports, failed, output, processor) = try await Rule.Application.Coverage.exports(manifest: manifest, root: root, build: build)
            guard failed == 0 else { throw .unmeasured("the tests fail before anything is broken:\n\(Self.tail(output))") }
            guard !exports.isEmpty else { throw .unmeasured("the tests gave no coverage record") }
            let export = Rule::Rule.Coverage.Export(exports)
            let mangled = export.functions(root: root, libraries: libraries).map(\.mangled)
            let excepted = Rule::Rule.Coverage.Demangling.exceptions(try await Rule.Application.Coverage.demangled(mangled, ["--expand"]))
            let all = export.regions(root: root, libraries: libraries, excepting: Swift.Set(excepted.keys))
            let unrecordable = sources.mapValues { Rule::Rule.Coverage.Unrecordable(source: $0) }
            let judged = all.filter { region in
                unrecordable[region.file].map { $0.exception(line: region.start.line, column: region.start.column) == nil } ?? false
            }
            return (judged, judged.filter { $0.count == 0 }, processor)
        }

        func tried(_ regions: [Rule::Rule.Coverage.Region]) async throws(Rule::Rule.Error) -> Rule.Application.Break.Outcome {
            let copy = "\(build)/break/\(root.split(separator: "/").last ?? "package")"
            let uses = Rule::Rule.Break.Uses(sources.values)
            let read = sources.sorted { $0.key < $1.key }.map { (file: $0.key, source: Rule::Rule.Break.Source($0.value, file: $0.key, uses: uses)) }
            let every = read.flatMap(\.source.breaks).filter { ($0.kind == .body) == bodies }
            let found = every.filter { candidate in
                (!exported || candidate.isPublic) && (changes.map(candidate.isOn) ?? true)
            }
            let reasons = try reasons()
            var left = Swift.Dictionary(uniqueKeysWithValues: Rule::Rule.Break.chosen(found, in: regions).enumerated().map { ($0.offset, $0.element) })
            var outcome = Rule.Application.Break.Outcome()
            let keys = Swift.Set(every.map(\.key))
            outcome.stale = reasons.given.keys.filter { !keys.contains($0) }.sorted()
            try await prepare(copy)
            let release = try await built(left, read, in: copy, .release)
            outcome.builds = release.builds
            outcome.building = release.processor
            outcome.refused = release.refused.sorted().compactMap { left.removeValue(forKey: $0) }
            let first = try await judged(left, in: copy, .release)
            outcome.running = first.processor
            outcome.unsteady = first.unsteady.map { ($0, .release) }
            let missed = left.filter { first.verdicts[$0.key] == .unnoticed }
            var verdicts = first.verdicts
            if !missed.isEmpty {
                let debug = try await built(missed, read, in: copy, .debug)
                outcome.debug.builds = debug.builds
                outcome.debug.building = debug.processor
                let second = try await judged(missed.filter { !debug.refused.contains($0.key) }, in: copy, .debug)
                outcome.debug.running = second.processor
                outcome.unsteady += second.unsteady.map { ($0, .debug) }
                outcome.debug.noticed = second.verdicts.count { $0.value != .unnoticed }
                verdicts.merge(second.verdicts) { $1 }
            }
            for (number, candidate) in left.sorted(by: { $0.key < $1.key }) {
                switch verdicts[number] {
                case .noticed: outcome.noticed += 1
                case .stopped: outcome.stopped += 1

                case .unnoticed, nil:
                    if let reason = reasons.given[candidate.key] {
                        outcome.reasoned.append((candidate, reason))
                    } else {
                        outcome.unnoticed.append(candidate)
                    }
                }
            }
            return outcome
        }

        typealias Built = (refused: Swift.Set<Swift.Int>, builds: Swift.Int, processor: Swift.Duration)

        private func built(
            _ breaks: [Swift.Int: Rule::Rule.Break],
            _ read: [(file: Swift.String, source: Rule::Rule.Break.Source)],
            in copy: Swift.String,
            _ configuration: Rule.Application.Test.Limits.Configuration
        ) async throws(Rule::Rule.Error) -> Built {
            var left = breaks
            var built: Built = ([], 0, .zero)
            while true {
                let byFile = Dictionary(grouping: left, by: \.value.file)
                for (file, source) in read {
                    let own = Swift.Dictionary(uniqueKeysWithValues: (byFile[file] ?? []).map { ($0.key, $0.value) })
                    try Rule.Application.Compose.write(source.written(own), at: "\(copy)/\(file)")
                }
                let compiled = try await compile(copy, configuration)
                built.builds += 1
                built.processor += compiled.processor
                if compiled.code == 0 { return built }
                let refused = Rule::Rule.Break.refused(compiled.output, root: copy, breaks: left)
                guard !refused.isEmpty else { throw .unmeasured("the broken copy does not build, and no break is the cause:\n\(Self.tail(compiled.output))") }
                built.refused.formUnion(refused)
                for number in refused { left.removeValue(forKey: number) }
            }
        }

        private func reasons() throws(Rule::Rule.Error) -> Rule::Rule.Break.Reasons {
            let path = try Rule.Application.Compose.path("\(root)/\(Rule::Rule.Break.Reasons.file)")
            guard File.System.Stat.exists(at: path) else { return .init("") }
            return .init(try Rule.Application.Rename.text(at: path))
        }

        private func prepare(_ copy: Swift.String) async throws(Rule::Rule.Error) {
            try Rule.Application.Compose.make(copy)
            let script = """
                find "$2" -mindepth 1 -maxdepth 1 ! -name .build -exec rm -rf {} + &&
                tar -C "$1" --exclude=.build --exclude=.git -cf - . | tar -C "$2" -xf -
                """
            let copied = try await Rule.Application.Sweep.Lint.run(["bash", "-o", "pipefail", "-c", script, "bash", root, copy])
            guard copied.code == 0 else { throw .filesystem("cannot copy the package to \(copy): \(copied.err)") }
            try Rule.Application.Compose.write(Rule::Rule.Break.Switch.manifest(manifest), at: "\(copy)/Package.swift")
            for library in libraries {
                let directory = library.directory.dropFirst(root.count)
                try Rule.Application.Compose.write(Rule::Rule.Break.Switch.source, at: "\(copy)\(directory)/\(Rule::Rule.Break.Switch.file)")
            }
        }

        private var directories: [Swift.String] {
            get throws(Rule::Rule.Error) {
                let nested = File.System.Stat.exists(at: try Rule.Application.Compose.path("\(root)/Tests/Package.swift"))
                return Rule.Application.Coverage.suites(manifest: manifest, nested: nested, build: "").map(\.package)
            }
        }

        private func compile(
            _ copy: Swift.String,
            _ configuration: Rule.Application.Test.Limits.Configuration
        ) async throws(Rule::Rule.Error) -> (code: Swift.Int, output: Swift.String, processor: Swift.Duration) {
            var processor = Swift.Duration.zero
            for directory in try directories {
                let command = ["swift"] + configuration.build + ["--package-path", "\(copy)/\(directory)"]
                let built = try await Rule.Application.Break.Timed.run(command, times: "\(copy)/times")
                processor += built.processor
                guard built.code == 0 else { return (built.code, built.output, processor) }
            }
            return (0, "", processor)
        }

        private func runners(
            in copy: Swift.String,
            _ configuration: Rule.Application.Test.Limits.Configuration
        ) throws(Rule::Rule.Error) -> [Runner] {
            var runners: [Runner] = []
            for directory in try directories {
                let limits = Rule.Application.Test.Limits(root: copy, json: false, runaway: 0)
                runners += try limits.runners(in: directory, configuration).map { ($0.path, "\(copy)/\(directory)", []) }
            }
            guard !runners.isEmpty else { throw .unmeasured("the build wrote no test runner; breaks are tried on Linux") }
            return runners
        }

        private func judged(
            _ breaks: [Swift.Int: Rule::Rule.Break],
            in copy: Swift.String,
            _ configuration: Rule.Application.Test.Limits.Configuration
        ) async throws(Rule::Rule.Error) -> Judged {
            let runners = try await steady(try runners(in: copy, configuration), in: copy, configuration)
            let start = Swift.ContinuousClock.now
            let whole = try await Self.run(nil, runners, seconds: Rule::Rule.Limits.runaway, clock: 600, times: "\(copy)/times")
            guard whole.verdict == .unnoticed else { throw .unmeasured("the tests fail in the \(configuration.rawValue) copy with every break switched off") }
            var processor = whole.processor
            var verdicts: [Swift.Int: Rule.Application.Break.Verdict] = [:]
            let seconds = 2 + 5 * Swift.Int(whole.processor.components.seconds + 1)
            let clock = 20 + 3 * Swift.Int((Swift.ContinuousClock.now - start).components.seconds + 1)
            let ordered = breaks.sorted { $0.key < $1.key }
            let runs: [Swift.Result<Run, Rule::Rule.Error>] = await Async.Fanout(jobs: 4).map(ordered) { entry in
                do throws(Rule::Rule.Error) {
                    return .success(try await Self.run(entry.key, runners, seconds: seconds, clock: clock, times: "\(copy)/times-\(entry.key)"))
                } catch {
                    return .failure(error)
                }
            }
            for (entry, result) in zip(ordered, runs) {
                let run: Run
                switch result {
                case .success(let value): run = value
                case .failure(let error): throw error
                }
                processor += run.processor
                verdicts[entry.key] = run.verdict
            }
            return (verdicts, processor, runners.flatMap(\.skipped))
        }

        typealias Judged = (verdicts: [Swift.Int: Rule.Application.Break.Verdict], processor: Swift.Duration, unsteady: [Rule::Rule.Limits.Test])

        typealias Run = (verdict: Rule.Application.Break.Verdict, processor: Swift.Duration)

        static func run(
            _ number: Swift.Int?,
            _ runners: [Runner],
            seconds: Swift.Int,
            clock: Swift.Int,
            times: Swift.String,
            events: Swift.String? = nil
        ) async throws(Rule::Rule.Error) -> Run {
            defer { Rule.Application.Sweep.remove(times) }
            var processor = Swift.Duration.zero
            for runner in runners {
                let program =
                    ["env", "-C", runner.place, "\(Rule::Rule.Break.Switch.variable)=\(number.map { "\($0)" } ?? "")", "timeout", "-k", "1", "\(clock)"]
                    + [runner.path, "--testing-library", "swift-testing", "--no-parallel"]
                    + runner.skipped.flatMap { ["--skip", $0.filter] }
                    + (events.map { ["--event-stream-output-path", $0, "--event-stream-version", "0"] } ?? [])
                let ended = try await Rule.Application.Break.Timed.run(
                    program,
                    script: Rule.Application.Test.Limits.script(shown: false),
                    limits: ["\(seconds)"],
                    times: times
                )
                processor += ended.processor
                let verdict = Rule.Application.Break.Verdict(code: ended.code)
                if verdict != .unnoticed { return (verdict, processor) }
            }
            return (.unnoticed, processor)
        }

        static func tail(_ output: Swift.String) -> Swift.String {
            let lines = output.split(separator: "\n")
            let errors = lines.filter { $0.contains("error:") }
            return (errors.isEmpty ? lines.suffix(20) : errors.prefix(20)).joined(separator: "\n")
        }
    }

    extension Rule.Application.Break.Trial {
        func show(_ regions: Regions, json: Swift.Bool) {
            let shown = Rule::Rule.Coverage.Region.outermost(regions.unrun)
            for region in shown {
                let text = sources[region.file].map(region.text) ?? ""
                if json {
                    print(
                        JSON.object([
                            ("state", .string("unrun")), ("file", .string(region.file)), ("line", .number(region.start.line)),
                            ("column", .number(region.start.column)), ("last line", .number(region.end.line)),
                            ("last column", .number(region.end.column)), ("text", .string(text)),
                        ]).serialize()
                    )
                } else {
                    let place = "\(region.file):\(region.start.line):\(region.start.column)-\(region.end.line):\(region.end.column)"
                    print("unrun\t\(place)\t\(text.prefix(80))")
                }
            }
            if json {
                print(
                    JSON.object([
                        ("stretches", .number(regions.all.count)), ("unrun", .number(regions.unrun.count)), ("outermost", .number(shown.count)),
                        ("coverage processor", .number(regions.processor.milliseconds)),
                    ]).serialize()
                )
            } else {
                print(
                    "\(regions.unrun.count) of \(regions.all.count) stretches never ran, \(shown.count) of them not inside another; the build and run with coverage used \(Rule::Rule.Limits.spelled(regions.processor)) of processor time"
                )
            }
        }

        func show(_ outcome: Rule.Application.Break.Outcome, json: Swift.Bool) {
            for (state, breaks) in [("unnoticed", outcome.unnoticed), ("refused", json ? outcome.refused : [])] {
                for found in breaks {
                    if json {
                        print(
                            JSON.object([
                                ("state", .string(state)), ("kind", .string(found.kind.spelled)), ("file", .string(found.file)),
                                ("line", .number(found.position.line)), ("change", .string(found.change)), ("key", .string(found.key)),
                            ]).serialize()
                        )
                    } else {
                        print("\(state)\t\(found.file):\(found.position.line)\t\(found.change)\t\(found.key)")
                    }
                }
            }
            for (found, reason) in outcome.reasoned {
                if json {
                    print(
                        JSON.object([
                            ("state", .string("reasoned")), ("file", .string(found.file)), ("line", .number(found.position.line)),
                            ("change", .string(found.change)), ("key", .string(found.key)), ("reason", .string(reason)),
                        ]).serialize()
                    )
                } else {
                    print("reasoned\t\(found.file):\(found.position.line)\t\(found.change)\t\(reason)")
                }
            }
            for (test, configuration) in outcome.unsteady {
                if json {
                    print(
                        JSON.object([
                            ("state", .string("unsteady test")), ("test", .string(test.id)), ("build", .string(configuration.rawValue)),
                        ]).serialize()
                    )
                } else {
                    print("unsteady test\t\(test.name)\tfails now and then in the \(configuration.rawValue) build with nothing broken; it was left out")
                }
            }
            for key in outcome.stale {
                if json {
                    print(JSON.object([("state", .string("stale reason")), ("key", .string(key))]).serialize())
                } else {
                    print("stale reason\t\(key)\tno break has this key any more; delete its line in \(Rule::Rule.Break.Reasons.file)")
                }
            }
            let tried = outcome.unnoticed.count + outcome.reasoned.count + outcome.noticed + outcome.stopped
            if json {
                print(
                    JSON.object([
                        ("breaks", .number(tried + outcome.refused.count)), ("refused", .number(outcome.refused.count)), ("tried", .number(tried)),
                        ("noticed", .number(outcome.noticed)), ("stopped", .number(outcome.stopped)), ("unnoticed", .number(outcome.unnoticed.count)),
                        ("reasoned", .number(outcome.reasoned.count)),
                        ("builds", .number(outcome.builds)), ("build processor", .number(outcome.building.milliseconds)),
                        ("run processor", .number(outcome.running.milliseconds)),
                        ("noticed in debug", .number(outcome.debug.noticed)), ("debug builds", .number(outcome.debug.builds)),
                        ("debug build processor", .number(outcome.debug.building.milliseconds)),
                        ("debug run processor", .number(outcome.debug.running.milliseconds)),
                    ]).serialize()
                )
            } else {
                print(
                    "\(tried + outcome.refused.count) breaks: \(outcome.refused.count) refused by the compiler, \(outcome.noticed) noticed, \(outcome.stopped) stopped by a limit, \(outcome.unnoticed.count) unnoticed, \(outcome.reasoned.count) with a recorded reason; \(outcome.builds) builds used \(Rule::Rule.Limits.spelled(outcome.building)) of processor time, the runs \(Rule::Rule.Limits.spelled(outcome.running)); \(outcome.debug.noticed) were noticed only in a debug build, which used \(Rule::Rule.Limits.spelled(outcome.debug.building + outcome.debug.running))"
                )
            }
        }
    }
#endif
