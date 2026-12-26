#if Command
    import File_System
    import Rule
    import Rule_Fork
    import Rule_Sweep

    extension Rule.Application.Fork.Oracle {
        static func together(
            _ sought: Rule::Rule.Fork.Oracle.Listing,
            among group: Rule::Rule.Fork.Oracle.Listing,
            in package: Swift.String,
            against original: Swift.String,
            logs: Swift.String,
            silence: Swift.Int
        ) async throws(Rule::Rule.Error) -> (original: Rule::Rule.Fork.Oracle.Together, fork: Rule::Rule.Fork.Oracle.Together) {
            var theirs = Rule::Rule.Fork.Oracle.Together(group)
            var ours = Rule::Rule.Fork.Oracle.Together(group)
            while !theirs.isOver(for: sought) {
                try await Self.round(of: group, in: original, named: "\(logs)/together-original-\(theirs.rounds + 1)", into: &theirs, silence: silence)
            }
            guard sought.tests.contains(where: { theirs.failures(of: $0) > 0 }) else { return (theirs, ours) }
            while ours.rounds < theirs.rounds {
                try await Self.round(of: group, in: package, named: "\(logs)/together-fork-\(ours.rounds + 1)", into: &ours, silence: silence)
            }
            return (theirs, ours)
        }

        private static func round(
            of group: Rule::Rule.Fork.Oracle.Listing,
            in package: Swift.String,
            named name: Swift.String,
            into counted: inout Rule::Rule.Fork.Oracle.Together,
            silence: Swift.Int
        ) async throws(Rule::Rule.Error) {
            let directory = File.Directory(try Rule.Application.Compose.path(package))
            var reports: [Swift.String] = []
            var spread: Swift.Set<Swift.String> = []
            let width = Rule::Rule.Fork.Oracle.Together.width
            for first in stride(from: 0, to: group.tests.count, by: width) {
                let part = group.tests[first..<Swift.min(first + width, group.tests.count)]
                let results = await withTaskGroup(of: Result<Whole, Rule::Rule.Error>.self) { tasks in
                    for (number, test) in part.enumerated() {
                        tasks.addTask {
                            do throws(Rule::Rule.Error) {
                                return .success(
                                    try await Whole(
                                        in: directory,
                                        report: "\(name)-\(first + number + 1).xml",
                                        log: "\(name)-\(first + number + 1).log",
                                        filters: ["--ignore-lock"] + Rule::Rule.Fork.Oracle.Listing(tests: [test]).filters,
                                        silence: silence,
                                        timeout: 600
                                    )
                                )
                            } catch {
                                return .failure(error)
                            }
                        }
                    }
                    var results: [Result<Whole, Rule::Rule.Error>] = []
                    for await result in tasks { results.append(result) }
                    return results
                }
                for result in results {
                    let run = try result.get()
                    reports += run.reports
                    spread.formUnion(run.spread)
                }
            }
            counted.take(reports: reports, spread: spread)
        }
    }
#endif
