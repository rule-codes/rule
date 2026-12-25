#if Command
    import Kernel
    import Console
    import DWARF
    import File_System
    import JSON
    import Object_Code
    import Process
    import Rule
    import Rule_Limits

    extension Rule.Application.Test {
        struct Limits {
            let root: Swift.String
            let json: Swift.Bool
            let runaway: Swift.Int
        }
    }

    extension Rule.Application.Test.Limits {
        typealias Runner = (target: Swift.String, path: Swift.String)

        static func here(json: Swift.Bool) throws(Rule::Rule.Error) -> Self {
            .init(root: try Rule.Application.Test.Required.here(json: json).root, json: json, runaway: Rule::Rule.Limits.runaway)
        }

        static let build = Configuration.release.build

        static func script(shown: Swift.Bool) -> Swift.String {
            """
            times=$1; seconds=$2; shift 2
            ulimit -S -t "$seconds" && ulimit -H -t "$((seconds + 5))"
            LC_NUMERIC=C TIMEFORMAT='%3U %3S'
            { time "$@" \(shown ? ">&3 2>&3" : "> /dev/null 2>&1"); } 3>&2 2>"$times"
            """
        }

        func measured(package: Swift.String, directories: [Swift.String]) async throws(Rule::Rule.Error) -> (findings: [Rule::Rule.Limits.Finding], code: Swift.Int32) {
            var findings: [Rule::Rule.Limits.Finding] = []
            var total = Swift.Duration.zero
            var count = 0
            var code: Swift.Int32 = 0
            for directory in directories {
                let runners = try runners(in: directory)
                guard !runners.isEmpty else { throw .unmeasured("the build of \(directory) wrote no test runner; the limits are measured on Linux") }
                findings += try symbols(in: directory, targets: runners.map(\.target))
                for runner in runners {
                    let isLive = Rule::Rule.Limits.isLive(target: runner.target)
                    let full = try await run(runner, in: directory, filter: nil)
                    if code == 0 { code = Rule::Rule.Limits.status(full.code) }
                    if full.isRunaway { findings.append(.runaway(runner.target, running: full.stream.running, after: runaway)) }
                    guard !isLive else { continue }
                    let empty = try await run(runner, in: directory, filter: Rule::Rule.Limits.nothing)
                    total += Swift.max(.zero, full.processor - empty.processor)
                    count += full.stream.ended.count
                    for (test, wall) in full.stream.ended where wall >= Rule::Rule.Limits.test {
                        if let verdict = try await alone(test, runner, in: directory, empty: empty.processor) { findings.append(.init(test, verdict)) }
                    }
                }
            }
            if let finding = Rule::Rule.Limits.Finding.package(package, processor: total) { findings.append(finding) }
            Console.Output.error("rule codes test --limits: \(count) tests used \(Rule::Rule.Limits.spelled(total)) of processor time\n")
            return (findings, code)
        }

        func alone(
            _ test: Rule::Rule.Limits.Test,
            _ runner: Runner,
            in directory: Swift.String,
            empty: Swift.Duration
        ) async throws(Rule::Rule.Error) -> Rule::Rule.Limits.Verdict? {
            var reruns: [Rule::Rule.Limits.Cost] = []
            for _ in 0..<Rule::Rule.Limits.reruns {
                let rerun = try await run(runner, in: directory, filter: test.filter)
                guard let wall = rerun.stream.ended.first(where: { $0.test.id == test.id })?.wall else {
                    throw .unmeasured("the test \(test.id) did not run alone")
                }
                reruns.append(.init(wall: wall, processor: Swift.max(.zero, rerun.processor - empty)))
                guard Rule::Rule.Limits.Verdict(reruns) != nil else { return nil }
            }
            return .init(reruns)
        }

        func run(
            _ runner: Runner,
            in directory: Swift.String,
            filter: Swift.String?
        ) async throws(Rule::Rule.Error) -> (stream: Rule::Rule.Limits.Stream, processor: Swift.Duration, code: Swift.Int32, isRunaway: Swift.Bool) {
            let scratch = "\(root)/.build/limits"
            try Rule.Application.Compose.make(scratch)
            let (times, events) = ("\(scratch)/times", "\(scratch)/events.jsonl")
            Rule.Application.Sweep.remove(events)
            var arguments = [runner.path, "--testing-library", "swift-testing", "--no-parallel"]
            arguments += ["--event-stream-output-path", events, "--event-stream-version", "0"]
            if let filter { arguments += ["--filter", filter] }
            let place = try Rule.Application.Compose.path(directory == "." ? root : "\(root)/\(directory)")
            let command = ["bash", "-c", Self.script(shown: filter == nil), "bash", times, "\(runaway)"] + arguments
            let code = try await Rule.Application.Compose.blocking { () throws(Rule::Rule.Error) -> Swift.Int32 in
                do throws(Process.Error) {
                    switch try Process.Spawn.run(.init(executable: "/usr/bin/env", arguments: command, directory: place)).status {
                    case .exited(let value): return value
                    case .signaled(let signal), .stopped(let signal): return 128 + signal
                    }
                } catch {
                    throw .process("cannot run \(runner.path): \(error)")
                }
            }
            guard let processor = Rule::Rule.Limits.Cost.processor(try Rule.Application.Rename.text(at: Rule.Application.Compose.path(times))) else {
                throw .unmeasured("bash gave no processor time for \(runner.path)")
            }
            let stopped = Self.isRunaway(code: code, processor: processor, runaway: runaway)
            return (.init(try Self.records(events), root: root), processor, code, stopped)
        }

        static func isRunaway(code: Swift.Int32, processor: Swift.Duration, runaway: Swift.Int) -> Swift.Bool {
            #if os(Windows)
                return false
            #else
                switch code - 128 {
                case Kernel.Signal.Number.cpuLimit.rawValue: return true
                case Kernel.Signal.Number.kill.rawValue: return processor >= .seconds(runaway)
                default: return false
                }
            #endif
        }

        static func records(_ events: Swift.String) throws(Rule::Rule.Error) -> [JSON] {
            let path = try Rule.Application.Compose.path(events)
            guard File.System.Stat.exists(at: path) else { return [] }
            return try Rule.Application.Rename.text(at: path).split(separator: "\n").compactMap { line in
                do throws(JSON.Error) { return try JSON.parse(Swift.String(line)) } catch { return nil }
            }
        }

        func runners(in directory: Swift.String, _ configuration: Configuration = .release) throws(Rule::Rule.Error) -> [Runner] {
            let products = "\(root)/\(directory)/.build/out/Products"
            guard File.System.Stat.exists(at: try Rule.Application.Compose.path(products)) else { return [] }
            let suffix = "-test-runner"
            var runners: [Runner] = []
            for kind in try Rule.Application.Sweep.Graph.entries(of: products).sorted() where kind.hasPrefix(configuration.folder) {
                for name in try Rule.Application.Sweep.Graph.entries(of: "\(products)/\(kind)").sorted() where name.hasSuffix(suffix) {
                    runners.append((Swift.String(name.dropLast(suffix.count)), "\(products)/\(kind)/\(name)"))
                }
            }
            return runners
        }
    }

    extension Rule.Application.Test.Limits {
        func symbols(in directory: Swift.String, targets: [Swift.String]) throws(Rule::Rule.Error) -> [Rule::Rule.Limits.Finding] {
            let judged = Swift.Set(targets.filter { !Rule::Rule.Limits.isLive(target: $0) })
            let objects = try Rule.Application.Allocations.objects(under: "\(root)/\(directory)/.build/out/Intermediates.noindex")
                .filter { Self.target(of: $0.label).map(judged.contains) ?? false }
            let graph: `Object Code`.Graph
            do throws(`Object Code`.Error) {
                graph = try `Object Code`.Graph(reading: objects)
            } catch {
                throw .unmeasured("cannot read the compiled tests: \(error)")
            }
            var places: Swift.Set<Rule::Rule.Limits.Import> = []
            for function in graph.functions {
                guard let target = Self.target(of: function.object) else { continue }
                for call in function.calls {
                    guard case .external(let symbol) = call.target, let forbidden = Rule::Rule.Limits.Forbidden(symbol: symbol) else { continue }
                    places.insert(.init(forbidden, target: target, place: call.line.flatMap(place)))
                }
                for reference in function.references {
                    guard let forbidden = Rule::Rule.Limits.Forbidden(symbol: reference.symbol) else { continue }
                    places.insert(.init(forbidden, target: target, place: reference.line.flatMap(place)))
                }
            }
            return Rule::Rule.Limits.Import.findings(places)
        }

        static func target(of object: Swift.String) -> Swift.String? {
            object.split(separator: "/").last { $0.hasSuffix("-p.build") }.map { Swift.String($0.dropLast("-p.build".count)) }
        }

        func place(_ line: `Object Code`.Line) -> Rule::Rule.Limits.Place? {
            guard line.line > 0, line.file.text.hasPrefix(root + "/") else { return nil }
            return .init(source: Swift.String(line.file.text.dropFirst(root.count + 1)), line: Swift.Int(clamping: line.line))
        }

        func show(_ findings: [Rule::Rule.Limits.Finding]) {
            for finding in findings {
                guard json else {
                    print(finding)
                    continue
                }
                print(
                    JSON.object([
                        ("rule", .string(finding.code.description)), ("subject", .string(finding.subject)),
                        ("file", finding.place.map { .string($0.source) } ?? .null), ("line", finding.place.map { .number($0.line) } ?? .null),
                        ("advice", .string(finding.advice)),
                    ]).serialize()
                )
            }
        }
    }
#endif
