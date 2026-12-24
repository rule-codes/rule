#if Command
    import Cardinal
    import File_System
    import JSON
    import Process
    import Rule
    import Rule_Composition
    import Sweep

    extension Rule.Application.Sweep.Part.Run {
        struct Built {
            var complete: Swift.Bool
            var seconds: Swift.Int
            var rounds: Swift.Int
        }

        mutating func build(fleet: Swift.String, logs: Swift.String) async throws(Rule::Rule.Error) -> Built {
            let started = Swift.ContinuousClock.now
            var arguments: [Swift.String] = []
            let members = Swift.Set(plan.members)
            for name in plan.members where !removed.contains(name) {
                arguments.append("\(fleet)/\(name)")
                if !plan.tested.contains(name) || offplatform.contains(name) { arguments += ["--without-tests", name] }
            }
            for name in command.untested where members.contains(name) { arguments += ["--without-tests", name] }
            for name in command.untraited where members.contains(name) { arguments += ["--without-traits", name] }
            if command.defaults { arguments.append("--default-traits") }
            let rule = command.rule.isEmpty ? (CommandLine.arguments.first ?? "rule") : command.rule
            let composed = "\(work)/composed"
            let log = "\(logs)/compose.log"
            let run = try await tool.run(
                [rule, "codes", "compose"] + arguments
                    + ["--build", "--platform", platform, "--configuration", command.configuration, "--rounds", "\(command.rounds)", "--weigh", "--into", composed],
                shown: "rule codes compose --build (\(plan.members.count - removed.count) repositories)",
                in: File.Directory(try Rule.Application.Compose.path(work)),
                log: log,
                timeout: .seconds(remaining),
                silence: .seconds(command.silence),
                watching: "\(composed)/logs"
            )
            for line in run.text.split(separator: "\n")
            where ["round", "layer", "built in", "added", "left out"].contains(where: { line.hasPrefix($0) }) || line.contains("repositories build") {
                print(line)
            }
            var rounds = 0
            do {
                rounds = try Rule.Application.Sweep.Graph.entries(of: "\(composed)/logs")
                    .filter { $0.hasPrefix("build-") && $0.hasSuffix(".log") }.count
            } catch {}
            let seconds = Swift.Int((Swift.ContinuousClock.now - started).components.seconds)
            let last = run.text.split(separator: "\n").last.map { Swift.String($0.prefix(400)) } ?? ""
            if case .signaled = run.status, Self.silent(run.text) {
                notrun("the build wrote no output for \(command.silence) s: \(Self.lastBuildLine(in: "\(composed)/logs") ?? last)")
                return .init(complete: false, seconds: seconds, rounds: rounds)
            }
            if case .signaled = run.status {
                notrun("the build did not end before the part's deadline: \(last)")
                return .init(complete: false, seconds: seconds, rounds: rounds)
            }
            let verdicts = try Rule.Application.Sweep.lines("\(composed)/results.jsonl")
            if case .exited(let code) = run.status, code > 1 || verdicts.isEmpty {
                let first = run.text.split(separator: "\n").first.map(Swift.String.init) ?? ""
                notrun("rule codes compose failed: \(first)")
                return .init(complete: false, seconds: seconds, rounds: rounds)
            }
            var complete = true
            for verdict in verdicts {
                let name = Swift.String(verdict["name"])
                guard let state = Sweep::Sweep.State(rawValue: Swift.String(verdict["state"])) else {
                    throw .configuration("rule codes compose gave \(name) a state no result has: \(Swift.String(verdict["state"]))")
                }
                let detail = Rule.Application.Sweep.Part.shortened(Swift.String(verdict["detail"]))
                switch state {
                case .green:
                    continue

                case .red:
                    if detail.hasPrefix("its tests do not ") { untested.insert(name) } else { removed.insert(name) }
                    say(name, .red, detail)

                case .notrun:
                    if detail.contains(Rule.Application.Compose.Reading.unreadable) {
                        removed.insert(name)
                    } else {
                        complete = false
                    }
                    say(name, .notrun, detail)

                default:
                    removed.insert(name)
                    say(name, state, detail)
                }
            }
            print("build: \(complete ? "yes" : "no") after \(rounds) builds, \(seconds) s")
            if complete { try weigh(composed) }
            if !complete { notrun("the build did not end") }
            return .init(complete: complete, seconds: seconds, rounds: rounds)
        }

        private func weigh(_ composed: Swift.String) throws(Rule::Rule.Error) {
            let file = "\(composed)/compile.jsonl"
            guard File.System.Stat.exists(at: try Rule.Application.Compose.path(file)) else { return }
            let lines = try Self.measures(try Rule.Application.Sweep.lines(file), of: Swift.Set(plan.tested), at: heads)
            try Rule.Application.Compose.write(lines.map { $0.json.serialize() + "\n" }.joined(), at: "\(work)/measures-\(plan.id).jsonl")
        }

        static func measures(_ compiled: [JSON], of tested: Swift.Set<Swift.String>, at heads: [Swift.String: Rule.Application.Sweep.Head]) throws(Rule::Rule.Error) -> [Sweep::Sweep.Measures] {
            var lines: [Sweep::Sweep.Measures] = []
            for line in compiled {
                let name = Swift.String(line["name"])
                guard tested.contains(name), let head = heads[name], let modules = line["modules"].array, !modules.isEmpty else { continue }
                var measures: [Sweep::Sweep.Measures.Measure] = []
                for module in modules {
                    guard let time = Swift.Int(module["milliseconds"]) else { throw .configuration("a module of \(name) has no compile time") }
                    measures.append(.init(suite: Swift.String(module["module"]), metric: "compile", value: Cardinal(UInt(clamping: time))))
                }
                lines.append(.init(owner: head.owner, name: name, sha: try head.commit(of: name), measures: measures))
            }
            return lines
        }

        static func lastBuildLine(in logs: Swift.String) -> Swift.String? {
            var entries: [Swift.String] = []
            do { entries = try Rule.Application.Sweep.Graph.entries(of: logs) } catch { return nil }
            let builds = entries.filter { $0.hasPrefix("build-") && $0.hasSuffix(".log") }
            let newest = builds.max { (Swift.Int($0.dropFirst(6).dropLast(4)) ?? 0) < (Swift.Int($1.dropFirst(6).dropLast(4)) ?? 0) }
            guard let newest else { return nil }
            var text = ""
            do { text = try Rule::Rule.Composition.text(at: try Rule.Application.Compose.path("\(logs)/\(newest)")) } catch { return nil }
            let line = Rule::Rule.Composition.Log.plain(text).split(separator: "\n").last { !$0.allSatisfy(\.isWhitespace) }
            return line.map { "\(newest): \(Rule.Application.Sweep.Part.shortened(Swift.String($0.prefix(400))))" }
        }
    }
#endif
