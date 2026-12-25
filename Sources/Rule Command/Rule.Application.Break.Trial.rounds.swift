#if Command
    import Async_Fanout
    import Rule
    import Rule_Limits

    extension Rule.Application.Break.Trial {
        static let rounds = 24

        func steady(
            _ runners: [Runner],
            in copy: Swift.String,
            _ configuration: Rule.Application.Test.Limits.Configuration
        ) async throws(Rule::Rule.Error) -> [Runner] {
            var steady = runners
            for (index, runner) in runners.enumerated() {
                let root = root
                let runs: [Swift.Result<Swift.Set<Rule::Rule.Limits.Test>, Rule::Rule.Error>] = await Async.Fanout(jobs: 4)
                    .map(Swift.Array(0..<Self.rounds)) { round in
                        do throws(Rule::Rule.Error) {
                            return .success(try await Self.failed(runner, root: root, events: "\(copy)/events-\(round)"))
                        } catch {
                            return .failure(error)
                        }
                    }
                var counts: [Rule::Rule.Limits.Test: Swift.Int] = [:]
                for run in runs { for test in try run.get() { counts[test, default: 0] += 1 } }
                if let broken = counts.first(where: { $0.value == Self.rounds })?.key {
                    throw .unmeasured("the test \(broken.name) fails in the \(configuration.rawValue) copy with every break switched off")
                }
                steady[index].skipped = counts.keys.sorted { $0.id < $1.id }
            }
            return steady
        }

        private static func failed(
            _ runner: Runner,
            root: Swift.String,
            events: Swift.String
        ) async throws(Rule::Rule.Error) -> Swift.Set<Rule::Rule.Limits.Test> {
            defer { Rule.Application.Sweep.remove(events) }
            let run = try await run(nil, [runner], seconds: Rule::Rule.Limits.runaway, clock: 600, times: "\(events)-times", events: events)
            guard run.verdict != .unnoticed else { return [] }
            let failed = Rule::Rule.Limits.Stream(try Rule.Application.Test.Limits.records(events), root: root).failed
            guard !failed.isEmpty else { throw .unmeasured("\(runner.path) fails with every break switched off, and names no test") }
            return failed
        }
    }
#endif
