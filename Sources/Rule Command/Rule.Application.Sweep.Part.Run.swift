#if Command
    import Cardinal
    import File_System
    import Git
    import JSON
    import Package_Manager_Model
    import Process
    package import Rule
    import Rule_Break
    import Rule_Composition
    import Rule_Sweep
    import Sweep
    internal import Package

    extension Rule.Application.Sweep.Part {
        struct Run {
            let command: Rule.Application.Sweep.Part
            let work: Swift.String
            let platform: Swift.String
            let started: Swift.ContinuousClock.Instant
            let end: Swift.ContinuousClock.Instant
            let whole: [Swift.String]
            var plan: Rule::Rule.Composition.Plan.Part
            let heads: [Swift.String: Rule.Application.Sweep.Head]
            let graph: [Swift.String: Rule::Rule.Composition.Plan.Node]
            let offplatform: Swift.Set<Swift.String>
            var tool: Rule.Application.Compose
            var results: [Sweep::Sweep.Result] = []
            var done: Swift.Set<Swift.String> = []
            var removed: Swift.Set<Swift.String> = []
            var untested: Swift.Set<Swift.String> = []
            var measuring: Rule.Application.Sweep.Measuring? = nil
            let listing: Rule.Application.Sweep.Listing?
            var attempts: [Swift.String: [Sweep::Sweep.Attempt]] = [:]
            var unpassed: [Swift.String: [Sweep::Sweep.Unpassed]] = [:]
            var builds = 0
            var timing: Sweep::Sweep.Timing? = nil
            var measures = ""
            var lines: [Swift.String] = []

            init(_ command: Rule.Application.Sweep.Part) throws(Rule::Rule.Error) {
                self.command = command
                self.started = .now
                self.end = started.advanced(by: .seconds(command.deadline))
                let work = try Rule.Application.Sweep.Part.absolute(command.work)
                self.work = work
                self.platform = command.platform.isEmpty ? Rule.Application.Compose.platformName : command.platform
                let plan = Rule::Rule.Composition.Plan(json: try Rule.Application.Sweep.read("\(work)/plan.json"))
                guard let part = plan.parts.first(where: { $0.id == command.part }) else {
                    throw .configuration("plan.json has no part \(command.part)")
                }
                self.plan = part
                self.whole = part.tested
                self.heads = try Rule.Application.Sweep.heads("\(work)/heads.json")
                self.listing = try .init(in: work)
                var graph: [Swift.String: Rule::Rule.Composition.Plan.Node] = [:]
                for node in try Rule.Application.Sweep.graph("\(work)/graph.json") { graph[node.name] = node }
                self.graph = graph
                let os = platform.hasPrefix("linux") ? "linux" : "apple"
                self.offplatform = Swift.Set(graph.values.filter { !$0.runs(on: os) }.map(\.name))
                self.tool = .init(platform: platform, configuration: command.configuration)
            }
        }
    }

    extension Rule.Application.Sweep.Part {
        static func absolute(_ text: Swift.String) throws(Rule::Rule.Error) -> Swift.String {
            try Rule.Application.Compose.make(text)
            let path = try Rule.Application.Compose.path(text)
            do throws(File.System.Canonical.Error) {
                return "\(try File.System.Canonical.resolve(path))"
            } catch {
                throw .filesystem("cannot resolve \(text): \(error)")
            }
        }

        static func shortened(_ text: Swift.String) -> Swift.String {
            for marker in ["/fleet/", "/packages/"] {
                guard let range = text.firstRange(of: marker) else { continue }
                let start = text[..<range.lowerBound].lastIndex { $0 == " " || $0 == ":" }.map { text.index(after: $0) } ?? text.startIndex
                guard text[start] == "/" else { continue }
                return Swift.String(text[..<start]) + Swift.String(text[range.upperBound...])
            }
            return text
        }
    }

    extension Rule.Application.Sweep.Part.Run {
        mutating func test(fleet: Swift.String, logs: Swift.String) async throws(Rule::Rule.Error) {
            let composed = File.Directory(try Rule.Application.Compose.path("\(work)/composed"))
            let asked = Swift.ContinuousClock.now
            let listing = try await tool.swift(
                ["test", "--skip-build"] + tool.configurationArguments + ["--list-tests"],
                in: composed,
                log: "\(logs)/list.txt",
                timeout: .seconds(command.listing),
                silence: .seconds(command.silence)
            )
            print("listing: \(listing.status) after \((Swift.ContinuousClock.now - asked).components.seconds) s")
            if case .signaled = listing.status {
                notrun(Self.silent(listing.text) ? "listing the tests wrote no output for \(command.silence) s" : "listing the tests did not end within \(command.listing) s")
                return
            }
            let listed = listing.text.split(separator: "\n").map(Swift.String.init)
            let modules = Swift.Set(
                listed.compactMap { line -> Swift.String? in
                    let module = line.prefix { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
                    return !module.isEmpty && line.dropFirst(module.count).hasPrefix(".") ? Swift.String(module) : nil
                }
            )
            var map: [(name: Swift.String, modules: [Swift.String])] = []
            var forwarded: [Swift.String: [Swift.String: Swift.String]] = [:]
            let own = Self.declared(try Rule.Application.Sweep.lines("\(work)/composed/tests.jsonl"), among: plan.tested)
            let named = Swift.Set(own.values.joined()).union(plan.tested.map { Package::Package.Module(of: Self.suite(of: $0)).name })
            for name in plan.tested where !done.contains(name) && !removed.contains(name) {
                if offplatform.contains(name) {
                    let platforms = graph[name]?.platforms.joined(separator: ",") ?? ""
                    say(name, .offplatform, "its inventory row names platforms \(platforms), not \(platform.hasPrefix("linux") ? "linux" : "apple")")
                    continue
                }
                if command.untested.contains(name) {
                    say(name, .excepted, "an exception of this platform leaves its tests out")
                    continue
                }
                let suite = Package::Package.Module(of: Self.suite(of: name)).name
                var found = ((own[name] ?? []) + [suite]).filter(modules.contains)
                let lines = try await lines(of: name, in: composed, logs: logs)
                found += Swift.Set(lines.map { Self.key(listed: $0, among: named) }).subtracting(named).sorted()
                if found.contains(suite) { forwarded[name] = try Self.forwarded(by: suite, of: "\(fleet)/\(name)") }
                guard !found.isEmpty else {
                    let root = "\(fleet)/\(name)"
                    let proof: Rule::Rule.Sweep.Proof? =
                        if try !Self.declares(test: root) { .undeclared } else { try Self.isElsewhere(root, on: platform) ? .elsewhere : nil }
                    say(name, .green, "it builds; no test of it was found", proof: proof)
                    continue
                }
                let keys = Swift.Set(found)
                let tests = listed.count { keys.contains(Self.key(listed: $0, among: keys)) }
                print("listed \(name): \(tests) tests")
                map.append((name, found))
            }
            var failing: Swift.Set<Swift.String> = []
            var ran: Swift.Set<Swift.String> = []
            var partial: Swift.Set<Swift.String> = []
            var reports: [Swift.String] = []
            var told: [Swift.String: Sweep::Sweep.Attempt] = [:]
            var texts = ""
            var whole: [Swift.Int: Swift.Bool] = [:]
            var chunks: [Swift.String: Swift.Int] = [:]
            var index = 0
            while index < map.count {
                let chunk = Swift.Array(map[index..<Swift.min(index + Swift.max(command.chunk, 1), map.count)])
                let number = index / Swift.max(command.chunk, 1) + 1
                index += chunk.count
                guard remaining > 60 else { break }
                let limit = Swift.min(command.chunkTimeout, remaining)
                let started = Swift.ContinuousClock.now
                let run = try await run(
                    Self.filters(chunk.flatMap(\.modules), listed: listed, limit: Self.argument),
                    listed: Self.lines(listed, of: chunk.flatMap(\.modules)),
                    log: "\(logs)/test-chunk-\(number)",
                    events: "\(logs)/events-\(number)",
                    in: composed,
                    timeout: limit
                )
                let names = chunk.map(\.name)
                ran.formUnion(names)
                texts += run.text + "\n"
                print("chunk \(number): \(chunk.count) repositories, \(run.status) after \((Swift.ContinuousClock.now - started).components.seconds) s")
                reports += run.reports
                if run.batches > 1, run.status != .exited(code: 0) { partial.formUnion(names) }
                if case .exited(code: 0) = run.status {
                    let keys = Swift.Set(chunk.flatMap(\.modules))
                    let expected = listed.count { keys.contains(Self.key(listed: $0, among: keys)) }
                    if expected > 0, Rule::Rule.Composition.Log.tests(in: run.text) == expected, let proof = Rule::Rule.Sweep.Proof(log: run.text) {
                        whole[number] = proof == .tests(ran: expected, passed: expected)
                    }
                    for name in names { chunks[name] = number }
                    continue
                }
                let signs = ["✘", ": error: ", "Fatal error", "Assertion failed", "Precondition failed", "exited with signal", "crashed"]
                let unmeasured = Rule::Rule.Composition.Log.unmeasured(in: run.text)
                var failures = Rule::Rule.Composition.Log.plain(run.text).split(separator: "\n").filter { line in
                    signs.contains { line.contains($0) } && !Rule::Rule.Composition.Log.isSpread(line, of: unmeasured)
                }
                told.merge(Self.told(by: run.text, among: chunk, listed: listed, fleet: fleet)) { first, _ in first }
                var timedOut = false
                if case .signaled = run.status, Self.silent(run.text) {
                    timedOut = true
                    let test = Self.started(in: run.text)
                    failures.append("the chunk's run wrote no output for \(command.silence) s")
                    if let test, let place = Self.place(of: test, among: chunk, listed: listed) {
                        told[place.name] = .init(kind: .limit, detail: "a test hangs: no output for \(command.silence) s after \(test) started", tests: [place.test])
                    }
                } else if case .signaled = run.status {
                    timedOut = true
                    failures.append("the chunk's run did not end within \(limit) s")
                }
                guard !failures.isEmpty else { continue }
                let named = Self.named(by: failures, among: names, fleet: fleet)
                if !timedOut, !named.isEmpty { failing.formUnion(named) } else { failing.formUnion(names) }
            }
            let keys = Swift.Set(map.flatMap(\.modules))
            let xunit = Rule::Rule.Sweep.XUnit(reports: reports) { Self.key(of: Swift.String($0), among: keys) }
            let outcomes = Swift.Dictionary(grouping: Rule::Rule.Sweep.XUnit.outcomes(in: reports)) {
                Self.key(of: Swift.String($0.key.prefix { $0 != "/" }), among: keys)
            }
            let messages = Swift.Dictionary(grouping: Rule::Rule.Sweep.XUnit.failures(in: reports)) { Self.key(of: $0.suite, among: keys) }
            for entry in map where !done.contains(entry.name) {
                let theirs = Swift.Set(entry.modules)
                let own = listed.filter { theirs.contains(Self.key(listed: $0, among: theirs)) }
                let names = forwarded[entry.name] ?? [:]
                unpassed[entry.name] = Self.unpassed(in: texts, reports: reports, of: own, forwarded: names)
                var total = 0
                var failed = 0
                var missing = false
                var seconds = 0
                var counts: [Rule::Rule.Sweep.XUnit.Module] = []
                for module in entry.modules {
                    guard let counted = xunit.modules[module] else {
                        missing = true
                        total += own.count { Self.key(listed: $0, among: theirs) == module }
                        continue
                    }
                    counts.append(counted)
                    total += counted.tests
                    failed += counted.failed
                    seconds = Swift.max(seconds, counted.longest)
                }
                if !missing && failed == 0 && !partial.contains(entry.name) {
                    say(entry.name, .green, "its tests pass", proof: .init(modules: counts), seconds: seconds)
                } else if missing, total > 0, ran.contains(entry.name), !failing.contains(entry.name),
                    chunks[entry.name].flatMap({ whole[$0] }) == true
                {
                    say(entry.name, .green, "its tests pass (its chunk's run, without a report)", proof: .tests(ran: total, passed: total))
                } else {
                    let failures = entry.modules.flatMap { messages[$0] ?? [] }
                    let first: Sweep::Sweep.Attempt =
                        if let message = failures.first {
                            .init(
                                kind: .failed,
                                detail: Swift.String("\(message.suite)/\(message.name): \(message.message)".prefix(300)),
                                tests: Swift.Set(failures.map { "\($0.suite)/\($0.name)" }).sorted(),
                                seconds: Cardinal(UInt(clamping: seconds))
                            )
                        } else {
                            told[entry.name] ?? .init(kind: .shared, detail: "the run it shared with others gave no result for it")
                        }
                    attempts[entry.name, default: []].append(first)
                    if !late {
                        let before = Swift.Dictionary(entry.modules.flatMap { outcomes[$0] ?? [] }.map { ($0.key, $0.value) }, uniquingKeysWith: { first, _ in first })
                        try await alone(entry.name, modules: entry.modules, listed: own, forwarded: names, after: first, passed: before, in: composed, logs: logs)
                    } else if first.kind == .limit {
                        say(entry.name, .red, first.detail)
                    } else {
                        say(entry.name, .notrun, "the part's time ran out before its tests ran alone")
                    }
                }
            }
        }

        mutating func alone(
            _ name: Swift.String,
            modules: [Swift.String],
            listed: [Swift.String],
            forwarded: [Swift.String: Swift.String],
            after first: Sweep::Sweep.Attempt,
            passed before: [Swift.String: Swift.Bool],
            in composed: File.Directory,
            logs: Swift.String
        ) async throws(Rule::Rule.Error) {
            let started = Swift.ContinuousClock.now
            let run = try await run(
                Self.filters(modules, listed: listed, limit: Self.argument),
                listed: listed,
                log: "\(logs)/test-\(name)",
                events: "\(logs)/events-\(name)",
                in: composed,
                timeout: command.alone
            )
            let count = Rule::Rule.Composition.Log.tests(in: run.text) ?? 0
            let seconds = Swift.Int((Swift.ContinuousClock.now - started).components.seconds)
            print("\(name) alone: \(run.status), \(count) tests, \(seconds) s")
            let reports = run.reports
            unpassed[name] = Self.unpassed(in: run.text, reports: reports, of: listed, forwarded: forwarded)
            let second = Self.attempt((run.status, run.text), reports: reports, seconds: seconds, limit: command.alone)
            attempts[name, default: []].append(second)
            let unstable = Self.unstable(first: first, passed: before, second: second, passed: Rule::Rule.Sweep.XUnit.outcomes(in: reports))
            switch run.status {
            case _ where second.kind == .machine && Rule::Rule.Composition.Log.unstarted(in: run.text) != nil:
                say(name, .notrun, second.detail, tests: count, seconds: seconds, unstable: unstable)

            case .exited(let code) where Rule::Rule.Composition.Log.passed(exit: code, run.text):
                say(name, .green, Rule::Rule.Composition.Log.note("its tests pass", run.text), proof: .init(log: run.text), seconds: seconds, unstable: unstable)

            case .signaled where Self.silent(run.text):
                let test = Self.started(in: run.text).map { "after \($0) started" } ?? "and no test had started"
                say(name, .red, "a test hangs: no output for \(command.silence) s \(test)", tests: count, seconds: seconds, unstable: unstable)

            case _ where second.kind == .memory:
                say(name, .notrun, second.detail, tests: count, seconds: seconds, unstable: unstable)

            case .signaled:
                say(name, .red, "a test fails: its tests did not end within \(command.alone) s", tests: count, seconds: seconds, unstable: unstable)

            default:
                let named =
                    Rule::Rule.Sweep.Reason(log: run.text).text
                    ?? Rule::Rule.Composition.Log.failure(in: run.text).map(Rule.Application.Sweep.Part.shortened)
                if named == nil {
                    let tail = Rule::Rule.Composition.Log.plain(run.text).split(separator: "\n").suffix(60)
                    print("\(name): the run names no failure; the end of its log:\n\(tail.joined(separator: "\n"))")
                }
                let first = named ?? "swift test ended with \(run.status): \(Rule::Rule.Composition.Log.unexplained(in: run.text))"
                say(name, .red, "a test fails: \(first)", tests: count, seconds: seconds, unstable: unstable)
            }
        }

        static func unpassed(
            in log: Swift.String,
            reports: [Swift.String],
            of listed: [Swift.String],
            forwarded: [Swift.String: Swift.String] = [:]
        ) -> [Sweep::Sweep.Unpassed] {
            let known = Swift.Set(listed)
            return Rule::Rule.Sweep.Unpassed.tests(log: log, reports: reports, listed: listed).filter { known.contains($0.test) }.map { test in
                guard let slash = test.test.firstIndex(of: "/"), let own = forwarded[Swift.String(test.test[..<slash])] else { return test }
                return .init(test: own + test.test[slash...], outcome: test.outcome, reason: test.reason)
            }
        }

        static func forwarded(by suite: Swift.String, of checkout: Swift.String) throws(Rule::Rule.Error) -> [Swift.String: Swift.String] {
            let member = try Rule::Rule.Composition.Member(checkout: File.Directory(try Rule.Application.Compose.path(checkout)))
            let cases = try Rule::Rule.Composition([member]).cases(of: member)
            let names = Rule::Rule.Composition.forwarded(cases).map { ("\(suite).\($0.name)", "\($0.module).\($0.found.name)") }
            return .init(names, uniquingKeysWith: { first, _ in first })
        }

        static func suite(of repository: Swift.String) -> Swift.String {
            "\(Rule::Rule.Composition.Member.suite(of: .init(_unchecked: repository.lowercased())))"
        }

        static func key(of classname: Swift.String, among keys: Swift.Set<Swift.String>) -> Swift.String {
            let module = Swift.String(classname.prefix { $0 != "." })
            return keys.contains(module) ? module : classname
        }

        static func key(listed line: Swift.String, among keys: Swift.Set<Swift.String>) -> Swift.String {
            var quoted = false
            var end = line.startIndex
            for index in line.indices {
                if line[index] == "`" { quoted.toggle() }
                if line[index] == "/", !quoted { end = index }
            }
            let suite = end == line.startIndex ? line : Swift.String(line[..<end])
            return key(of: suite.replacing("/", with: "."), among: keys)
        }

        static func filter(_ keys: [Swift.String]) -> Swift.String {
            "^(\(keys.map(alternative).joined(separator: "|")))"
        }

        private static func alternative(_ key: Swift.String) -> Swift.String {
            escaped(key) + (key.contains(".") ? "/" : "\\.")
        }

        private static func escaped(_ name: Swift.String) -> Swift.String {
            var pattern = ""
            for character in name {
                if character == "." {
                    pattern += "[./]"
                    continue
                }
                if "\\^$|?*+()[]{}".contains(character) { pattern += "\\" }
                pattern.append(character)
            }
            return pattern
        }

        static var argument: Swift.Int { 64_000 }

        static func filters(_ keys: [Swift.String], listed: [Swift.String], limit: Swift.Int) -> [Swift.String] {
            let known = Swift.Set(keys)
            var tests: [Swift.String: [Swift.String]] = [:]
            var total = 0
            for line in listed {
                let key = Self.key(listed: line, among: known)
                guard known.contains(key) else { continue }
                tests[key, default: []].append(line)
                total += line.utf8.count + 1
            }
            guard total > limit else { return [filter(keys)] }
            func size(_ lines: [Swift.String]) -> Swift.Int { lines.reduce(0) { $0 + $1.utf8.count + 1 } }
            var pieces: [(pattern: Swift.String, size: Swift.Int)] = []
            for key in keys {
                let lines = tests[key] ?? []
                guard size(lines) > limit else {
                    pieces.append((alternative(key), size(lines)))
                    continue
                }
                var order: [Swift.String] = []
                var suites: [Swift.String: [Swift.String]] = [:]
                for line in lines {
                    let suite = Self.suite(listed: line, under: key)
                    if suites[suite] == nil { order.append(suite) }
                    suites[suite, default: []].append(line)
                }
                for suite in order {
                    let lines = suites[suite] ?? []
                    if size(lines) > limit {
                        pieces += lines.map { (escaped($0) + "(/|$)", size([$0])) }
                    } else {
                        pieces.append((escaped(suite) + "(/|$)", size(lines)))
                    }
                }
            }
            var batches: [[Swift.String]] = []
            var batch: [Swift.String] = []
            var held = 0
            for piece in pieces {
                if !batch.isEmpty, held + piece.size > limit {
                    batches.append(batch)
                    batch = []
                    held = 0
                }
                batch.append(piece.pattern)
                held += piece.size
            }
            batches.append(batch)
            return batches.map { "^(\($0.joined(separator: "|")))" }
        }

        private static func suite(listed line: Swift.String, under key: Swift.String) -> Swift.String {
            var quoted = false
            var first: Swift.String.Index?
            var last: Swift.String.Index?
            for index in line.indices {
                if line[index] == "`" { quoted.toggle() }
                if line[index] == "/", !quoted {
                    first = first ?? index
                    last = index
                }
            }
            guard let end = key.contains(".") ? last : first else { return line }
            return Swift.String(line[..<end])
        }

        static func lines(_ listed: [Swift.String], of modules: [Swift.String]) -> [Swift.String] {
            let keys = Swift.Set(modules)
            return listed.filter { keys.contains(key(listed: $0, among: keys)) }
        }

        static func reports(events: Swift.String, log: Swift.String, listed: [Swift.String]) -> [Swift.String] {
            let swiftTesting = Rule::Rule.Sweep.XUnit.report(of: events)
            var reports = swiftTesting.map { [$0] } ?? []
            if swiftTesting != nil || !listed.contains(where: { $0.hasSuffix(")") }),
                let xctest = Rule::Rule.Sweep.XUnit.report(ofXCTest: log, listed: listed)
            {
                reports.append(xctest)
            }
            return reports
        }

        static func declared(_ lines: [JSON], among names: [Swift.String]) -> [Swift.String: [Swift.String]] {
            var declared: [Swift.String: [Swift.String]] = [:]
            for line in lines {
                declared[repository(of: Swift.String(line["name"]), among: names)] = (line["modules"].array ?? []).map { Swift.String($0) }
            }
            return declared
        }

        func run(
            _ filters: [Swift.String],
            listed: [Swift.String],
            log: Swift.String,
            events: Swift.String,
            in composed: File.Directory,
            timeout: Swift.Int
        ) async throws(Rule::Rule.Error) -> (status: Process.Status, text: Swift.String, reports: [Swift.String], batches: Swift.Int) {
            let started = Swift.ContinuousClock.now
            var status = Process.Status.exited(code: 0)
            var texts: [Swift.String] = []
            var reports: [Swift.String] = []
            for (index, filter) in filters.enumerated() {
                let suffix = index == 0 ? "" : "-\(index + 1)"
                let file = "\(events)\(suffix).jsonl"
                let left = Swift.max(1, timeout - Swift.Int((Swift.ContinuousClock.now - started).components.seconds))
                let run = try await tool.swift(
                    ["test", "--skip-build"] + tool.configurationArguments + ["--filter", filter, "--event-stream-version", "0", "--event-stream-output-path", file],
                    in: composed,
                    log: "\(log)\(suffix).log",
                    timeout: .seconds(left),
                    silence: .seconds(command.silence),
                    watching: file
                )
                texts.append(run.text)
                var stream = ""
                do { stream = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path(file)) } catch {}
                reports += Self.reports(events: stream, log: run.text, listed: listed)
                if status == .exited(code: 0) { status = run.status }
                if case .signaled = run.status {
                    status = run.status
                    break
                }
            }
            return (status, texts.joined(separator: "\n"), reports, filters.count)
        }

        func lines(of name: Swift.String, in composed: File.Directory, logs: Swift.String) async throws(Rule::Rule.Error) -> [Swift.String] {
            let products = "\(composed.path)/.build/out/Products"
            var folders: [Swift.String] = []
            do { folders = try Rule.Application.Sweep.Graph.entries(of: products) } catch {}
            for folder in folders.sorted() where folder.lowercased().hasPrefix(command.configuration) {
                let runner = "\(products)/\(folder)/\(Self.suite(of: name))-test-runner"
                guard File.System.Stat.exists(at: try Rule.Application.Compose.path(runner)) else { continue }
                let listing = try await tool.run(
                    [runner, "--testing-library", "swift-testing", "--list-tests"],
                    shown: "\(name) (package)-test-runner --list-tests",
                    in: composed,
                    log: "\(logs)/list-\(name).txt",
                    timeout: .seconds(command.listing),
                    silence: .seconds(command.silence)
                )
                guard listing.status == .exited(code: 0) else { return [] }
                return listing.text.split(separator: "\n").map(Swift.String.init).filter { $0.contains("/") }
            }
            return []
        }

        static func attempt(
            _ run: (status: Process.Status, text: Swift.String),
            reports: [Swift.String],
            seconds: Swift.Int,
            limit: Swift.Int
        ) -> Sweep::Sweep.Attempt {
            let took = Cardinal(UInt(clamping: seconds))
            switch run.status {
            case .exited(let code) where Rule::Rule.Composition.Log.passed(exit: code, run.text):
                return .init(kind: .passed, detail: "", seconds: took)

            case .signaled where !silent(run.text) && seconds + 5 < limit:
                return .init(kind: .memory, detail: "its tests were killed after \(seconds) s while they ran alone; they may have run out of memory", seconds: took)

            case .signaled:
                let test = started(in: run.text)
                let detail = "its tests reached a time limit while they ran alone\(test.map { ", after \($0) started" } ?? "")"
                return .init(kind: .limit, detail: detail, tests: test.map { [$0] }, seconds: took)

            default:
                let failures = Rule::Rule.Sweep.XUnit.failures(in: reports)
                if failures.isEmpty, !Rule::Rule.Composition.Log.failed(in: run.text), let line = Rule::Rule.Composition.Log.unstarted(in: run.text) {
                    return .init(kind: .machine, detail: "the test runner did not start: \(line)", seconds: took)
                }
                if failures.isEmpty, Rule::Rule.Sweep.Outage.killed(in: run.text) {
                    return .init(kind: .memory, detail: "its tests were killed while they ran alone; they may have run out of memory", seconds: took)
                }
                let reason = Rule::Rule.Sweep.Reason(log: run.text)
                let tests = failures.isEmpty ? reason.failed : Swift.Set(failures.map { "\($0.suite)/\($0.name)" }).sorted()
                let detail =
                    failures.first.map { "\($0.suite)/\($0.name): \($0.message)" } ?? reason.trap ?? Rule::Rule.Composition.Log.failure(in: run.text)
                    ?? "\(run.status): \(Rule::Rule.Composition.Log.unexplained(in: run.text))"
                return .init(kind: .failed, detail: Swift.String(detail.prefix(300)), tests: tests.isEmpty ? nil : tests, seconds: took)
            }
        }

        static func unstable(
            first: Sweep::Sweep.Attempt,
            passed before: [Swift.String: Swift.Bool],
            second: Sweep::Sweep.Attempt,
            passed after: [Swift.String: Swift.Bool]
        ) -> [Swift.String] {
            let failed = first.tests ?? []
            if second.kind == .passed { return failed }
            let again = failed.filter { after[$0] == true }
            let anew = (second.tests ?? []).filter { before[$0] == true }
            return Swift.Set(again + anew).sorted()
        }

        static func told(
            by log: Swift.String,
            among chunk: [(name: Swift.String, modules: [Swift.String])],
            listed: [Swift.String],
            fleet: Swift.String
        ) -> [Swift.String: Sweep::Sweep.Attempt] {
            let reason = Rule::Rule.Sweep.Reason(log: log)
            var tests = reason.failed.map { (test: $0, detail: reason.issues.first { [test = $0] in $0.contains(test) } ?? "\($0) failed") }
            if let trap = reason.trap {
                let named = Self.named(by: [trap[...]], among: chunk.map(\.name), fleet: fleet)
                tests += reason.running.filter { test in
                    reason.running.count == 1 || place(of: test, among: chunk, listed: listed).map { named.contains($0.name) } == true
                }.map { ($0, trap) }
            }
            var told: [Swift.String: Sweep::Sweep.Attempt] = [:]
            for (test, detail) in tests {
                guard let place = place(of: test, among: chunk, listed: listed) else { continue }
                var attempt = told[place.name] ?? .init(kind: .failed, detail: Swift.String(detail.prefix(300)), tests: [])
                if attempt.tests?.contains(place.test) == false { attempt.tests?.append(place.test) }
                told[place.name] = attempt
            }
            return told
        }

        static func declares(test root: Swift.String) throws(Rule::Rule.Error) -> Swift.Bool {
            for manifest in ["\(root)/Package.swift", "\(root)/Tests/Package.swift"] {
                let path = try Rule.Application.Compose.path(manifest)
                guard File.System.Stat.exists(at: path) else { continue }
                if try Rule::Rule.Composition.text(at: path).contains("testTarget") { return true }
            }
            return false
        }

        static func isElsewhere(_ root: Swift.String, on platform: Swift.String) throws(Rule::Rule.Error) -> Swift.Bool {
            guard platform.hasPrefix("linux") || platform.hasPrefix("macos") else { return false }
            guard try !Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(root)/Package.swift")).contains("path:") else { return false }
            let path = try Rule.Application.Compose.path("\(root)/Tests")
            guard File(path).stat.isDirectory else { return false }
            let system = Rule::Rule.Break.Platform(system: platform.hasPrefix("linux") ? "Linux" : "macOS")
            var files: [File.Path] = []
            do {
                try File.Directory(path).walk.files { file in
                    if "\(file.path)".hasSuffix(".swift") { files.append(file.path) }
                    return .continue
                }
            } catch {
                return false
            }
            for file in files where system.compiles(try Rule::Rule.Composition.text(at: file)) { return false }
            return !files.isEmpty
        }

        static func silent(_ text: Swift.String) -> Swift.Bool {
            text.contains(Rule.Application.Compose.silent)
        }

        static func started(in text: Swift.String) -> Swift.String? {
            for line in Rule::Rule.Composition.Log.plain(text).split(separator: "\n").reversed() {
                if let open = line.firstRange(of: "Test Case '"), let close = line.firstRange(of: "' started") {
                    guard open.upperBound <= close.lowerBound else { continue }
                    return Swift.String(line[open.upperBound..<close.lowerBound])
                }
                if let open = line.firstRange(of: "Test "), let close = line.firstRange(of: " started."), !line.contains("Suite ") {
                    guard open.upperBound <= close.lowerBound else { continue }
                    return Swift.String(line[open.upperBound..<close.lowerBound])
                }
            }
            return nil
        }

        static func place(
            of test: Swift.String,
            among chunk: [(name: Swift.String, modules: [Swift.String])],
            listed: [Swift.String]
        ) -> (name: Swift.String, test: Swift.String)? {
            var name = test
            if name.hasPrefix("-[") && name.hasSuffix("]") {
                name = Swift.String(name.dropFirst(2).dropLast()).replacing(" ", with: ".")
            }
            let parts = name.split(separator: ".").suffix(2)
            let key = parts.count == 2 && !name.hasSuffix(")") ? parts.joined(separator: "/") : "/\(name)"
            var owners: Swift.Set<Swift.String> = []
            var lines: Swift.Set<Swift.String> = []
            let keys = Swift.Set(chunk.flatMap(\.modules))
            for line in listed where line.hasSuffix(key) || line.hasSuffix(".\(key)") {
                let module = Self.key(listed: line, among: keys)
                for entry in chunk where entry.modules.contains(module) {
                    owners.insert(entry.name)
                    lines.insert(line)
                }
            }
            guard let owner = owners.first, owners.count == 1 else { return nil }
            return (owner, lines.count == 1 ? lines.first ?? test : test)
        }

        static func named(by failures: [Swift.Substring], among names: [Swift.String], fleet: Swift.String) -> Swift.Set<Swift.String> {
            var named: Swift.Set<Swift.String> = []
            var files: Swift.Set<Swift.String> = []
            for line in failures {
                for marker in ["/fleet/", "/packages/"] {
                    guard let range = line.firstRange(of: marker) else { continue }
                    let name = line[range.upperBound...].prefix { $0 != "/" }
                    if !name.isEmpty { named.insert(Swift.String(name)) }
                }
                if let range = line.firstRange(of: " at ") {
                    let file = line[range.upperBound...].prefix { $0 != ":" }
                    if file.hasSuffix(".swift"), !file.contains("/") { files.insert(Swift.String(file)) }
                }
            }
            if !files.isEmpty {
                for name in names where !named.contains(name) {
                    let path: File.Path
                    do { path = try Rule.Application.Compose.path("\(fleet)/\(name)/Tests") } catch { continue }
                    guard File(path).stat.isDirectory else { continue }
                    var holds = false
                    do {
                        try File.Directory(path).walk.files { file in
                            let last = "\(file.path)".split(separator: "/").last.map(Swift.String.init) ?? ""
                            if files.contains(last) { holds = true }
                            return holds ? .break : .continue
                        }
                    } catch {}
                    if holds { named.insert(name) }
                }
            }
            return named.intersection(names)
        }
    }

    extension Rule.Application.Sweep.Part.Run {

        var late: Swift.Bool { Swift.ContinuousClock.now >= end }

        var remaining: Swift.Int {
            Swift.max(1, Swift.Int((end - .now).components.seconds))
        }

        mutating func say(
            _ name: Swift.String,
            _ state: Sweep::Sweep.State,
            _ detail: Swift.String,
            proof: Rule::Rule.Sweep.Proof? = nil,
            tests: Swift.Int? = nil,
            seconds: Swift.Int? = nil,
            unstable: [Swift.String] = []
        ) {
            guard !done.contains(name), whole.contains(name) else { return }
            done.insert(name)
            if attempts[name]?.last.map({ $0.kind == .crashed || $0.kind.isOutside }) != false {
                if state == .green {
                    attempts[name, default: []].append(.init(kind: .passed, detail: "", seconds: seconds.map { Cardinal(UInt(clamping: $0)) }))
                } else if state == .red {
                    let kind: Sweep::Sweep.Attempt.Kind = detail.contains(Rule::Rule.Composition.Failure.crash) ? .crashed : .failed
                    attempts[name, default: []].append(.init(kind: kind, detail: Swift.String(detail.prefix(300))))
                }
            }
            let result = Sweep::Sweep.Result(
                name: name,
                owner: heads[name]?.owner ?? Rule.organization,
                sha: heads[name].flatMap { Git.Object.ID(rawValue: $0.sha) },
                state: state,
                detail: detail,
                part: plan.id,
                platform: platform,
                tests: tests.map { Cardinal(UInt(clamping: $0)) },
                testing: seconds.map { Cardinal(UInt(clamping: $0)) },
                attempts: attempts[name]
            ).proved(by: proof).unstable(unstable).naming(unpassed[name] ?? [])
            results.append(result)
            print("\(result.state) \(name) \(result.detail.prefix(200))")
        }

        func dependents(of name: Swift.String) -> [Swift.String] {
            let members = Swift.Set(plan.members)
            var found: Swift.Set<Swift.String> = []
            var queue = [name]
            while let next = queue.popLast() {
                for member in members where graph[member]?.dependencies.contains(next) == true && !found.contains(member) {
                    found.insert(member)
                    queue.append(member)
                }
            }
            return found.sorted()
        }

        mutating func remove(_ name: Swift.String, because reason: Swift.String) {
            removed.insert(name)
            for dependent in dependents(of: name) {
                removed.insert(dependent)
                say(dependent, .notbuilt, "it depends on \(name): \(reason)")
            }
        }

        mutating func notrun(_ reason: Swift.String) {
            notrun(reason, of: plan.tested)
        }

        mutating func notrun(_ reason: Swift.String, of names: [Swift.String]) {
            for name in names { say(name, .notrun, reason) }
        }

        mutating func go() async throws(Rule::Rule.Error) {
            let logs = "\(work)/logs"
            try Rule.Application.Compose.make(logs)
            let version = try await tool.swift(["--version"], in: File.Directory(try Rule.Application.Compose.path(work)), log: "\(logs)/swift.txt")
            let measuring = Rule.Application.Sweep.Measuring(graph: graph, version: version.text, machine: command.image)
            self.measuring = measuring
            let toolchain = Sweep::Sweep.Toolchain(part: plan.id, swift: measuring.compiler, image: command.image)
            try Rule.Application.Compose.write(toolchain.json.serialize() + "\n", at: "\(work)/toolchain-\(plan.id).json")
            let fleet = "\(work)/fleet"
            try Rule.Application.Compose.make(fleet)
            let failed = await Rule.Application.Sweep.fetch(plan.members, heads: heads, into: fleet)
            for failure in failed {
                print("fetch failed: \(failure.name): \(failure.error)")
                attempts[failure.name] = Rule.Application.Sweep.unfetched(failure.error)
                say(failure.name, .notrun, "its checkout could not be fetched at the sweep's head")
                remove(failure.name, because: "its checkout could not be fetched")
            }
            for name in plan.members where !failed.contains(where: { $0.name == name }) {
                do throws(Rule::Rule.Error) {
                    try Rule.Application.Sweep.Form.apply(to: "\(fleet)/\(name)")
                } catch {
                    print("release form failed: \(name): \(error)")
                    say(name, .notrun, "its release form could not be derived")
                    remove(name, because: "its release form could not be derived")
                }
            }
            let fetched = plan.members.filter { !removed.contains($0) }.map { "\(heads[$0]?.owner ?? Rule.organization)/\($0)" }
            let mirrors = Rule.Application.Sweep.Package.Run.mirrors(fetched, in: fleet).serialize() + "\n"
            try Rule.Application.Compose.write(mirrors, at: "\(work)/mirrors.json")
            tool.mirrors = try Rule.Application.Compose.path("\(work)/mirrors.json")
            do throws(Rule::Rule.Error) {
                try await divide(fleet: fleet, logs: logs)
            } catch {
                notrun("the part stopped: \(error)", of: whole)
                try record()
                throw error
            }
            try record()
        }

        mutating func divide(fleet: Swift.String, logs: Swift.String) async throws(Rule::Rule.Error) {
            var parts = [plan]
            while !parts.isEmpty {
                plan = parts.removeFirst()
                parts = try await measure(fleet: fleet, logs: logs) + parts
            }
        }

        private mutating func measure(fleet: Swift.String, logs: Swift.String) async throws(Rule::Rule.Error) -> [Rule::Rule.Composition.Plan.Part] {
            builds += 1
            let logs = builds == 1 ? logs : "\(logs)/\(builds)"
            if builds > 1 {
                try Rule.Application.Compose.make(logs)
                try Self.move("\(work)/composed/logs", to: "\(logs)/before")
                print("build \(builds) of the part: \(plan.tested.count) repositories tested, \(plan.members.count) members")
            }
            let division = Rule::Rule.Composition.Plan.Division(nodes: graph)
            let built = try await build(fleet: fleet, logs: logs)
            guard built.lost == nil else {
                let reason = built.lost ?? ""
                let halves = remaining > Self.least ? division.halves(of: plan, without: done).sorted { $0.files < $1.files } : []
                if halves.isEmpty { notrun(reason) } else { print("the part is divided: \(reason)") }
                try measured()
                return halves
            }
            let apart = built.apart.filter { !done.contains($0) }
            plan.tested.removeAll(where: apart.contains)
            let tests = Swift.ContinuousClock.now
            try await test(fleet: fleet, logs: logs)
            let seconds = Swift.Int((Swift.ContinuousClock.now - tests).components.seconds)
            print("tests: \(seconds) s")
            notrun("the part ended before this repository's tests ran")
            try time(built, tests: seconds)
            guard !apart.isEmpty, remaining > Self.least else {
                notrun("\(Rule.Application.Compose.apart), and the part's time ran out before it was built apart", of: apart)
                try measured()
                return []
            }
            try measured()
            return [division.part(plan.id, testing: apart)]
        }

        static let least = 300

        static func move(_ folder: Swift.String, to place: Swift.String) throws(Rule::Rule.Error) {
            let from = try Rule.Application.Compose.path(folder)
            guard File(from).stat.isDirectory else { return }
            let target = try Rule.Application.Compose.path(place)
            do throws(File.System.Move.Error) {
                try File.System.Move.move(from: from, to: target)
            } catch {
                throw .filesystem("cannot move \(folder) to \(place): \(error)")
            }
        }

        private mutating func time(_ built: Built, tests: Swift.Int) throws(Rule::Rule.Error) {
            let next = Sweep::Sweep.Timing(
                part: plan.id,
                build: Cardinal(UInt(clamping: built.seconds)) + (timing?.build ?? .zero),
                rounds: Cardinal(UInt(clamping: built.rounds)) + (timing?.rounds ?? .zero),
                test: Cardinal(UInt(clamping: tests)) + (timing?.test ?? .zero)
            )
            timing = next
            let text = next.json.serialize() + "\n"
            try Rule.Application.Compose.write(text, at: "\(work)/timing.json")
            try Rule.Application.Compose.write(text, at: "\(work)/timing-\(plan.id).json")
        }

        private mutating func measured() throws(Rule::Rule.Error) {
            let check = Rule.Application.Sweep.Measuring.check(
                .tests,
                Rule.Application.Sweep.Measuring.settings(
                    platform: platform,
                    configuration: command.configuration,
                    defaults: command.defaults,
                    untraited: command.untraited
                )
            )
            let shard = try measuring.flatMap { measuring throws(Rule::Rule.Error) in
                try Rule.Application.Sweep.Listing.Shard(in: work, id: plan.id, measuring: measuring, kinds: [])
            }
            for result in results.dropFirst(lines.count) {
                var result = result
                result.measurement = measuring?.measurement(
                    of: result.name,
                    check: check,
                    roots: ["\(work)/composed"],
                    checkouts: "\(work)/composed/.build/checkouts"
                )
                try shard?.keep(result, platform: platform, check: check)
                lines.append(result.json.serialize() + "\n")
            }
        }

        mutating func record() throws(Rule::Rule.Error) {
            try measured()
            try Rule.Application.Compose.write(lines.joined(), at: "\(work)/results.jsonl")
            try Rule.Application.Compose.write(lines.joined(), at: "\(work)/results-\(plan.id).jsonl")
        }
    }
#endif
