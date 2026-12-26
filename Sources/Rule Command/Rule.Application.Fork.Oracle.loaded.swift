#if Command
    import File_System
    import Rule
    import Rule_Fork
    import Rule_Sweep

    extension Rule.Application.Fork.Oracle {
        static func loaded(
            _ run: Tested,
            in package: Swift.String,
            against untouched: inout Untouched,
            logs: Swift.String,
            silence: Swift.Int
        ) async throws(Rule::Rule.Error) -> Rule::Rule.Fork.Oracle.Listing {
            let measured = Swift.Set(run.measured.tests)
            for test in run.alone.tests where measured.contains(test) {
                print("test failed for the spread of its times alone, and passed when run by itself: \(test)")
            }
            var theirs = Rule::Rule.Fork.Oracle.Load(.init(tests: run.alone.tests.filter { !measured.contains($0) }))
            while !theirs.isOver, let whole = await untouched.whole(theirs.runs + 1) {
                theirs.take(reports: whole.reports, spread: whole.spread)
            }
            for test in theirs.failed.tests {
                print("test fails beside the other tests in the original too, and passes alone, so it is no gap: \(test)")
            }
            var ours = Rule::Rule.Fork.Oracle.Load(theirs.pending)
            var texts: [Swift.String] = []
            while !ours.isOver {
                let name = "\(logs)/again-\(ours.runs + 1)"
                let whole = try await Whole(
                    in: File.Directory(try Rule.Application.Compose.path(package)),
                    report: "\(name).xml",
                    log: "\(name).log",
                    silence: silence
                )
                ours.take(reports: whole.reports, spread: whole.spread, isLossFailure: true)
                texts.append(whole.text)
            }
            var shared: Swift.Set<Swift.String> = []
            var rounds: Swift.Int = 0
            let group = Rule::Rule.Fork.Oracle.Listing(tests: run.alone.tests.filter { !measured.contains($0) })
            if theirs.runs > 0, !ours.failed.tests.isEmpty, group.tests.count > 1 {
                let counted = try await Self.together(
                    ours.failed,
                    among: group,
                    in: package,
                    against: untouched.directory,
                    logs: logs,
                    silence: silence
                )
                rounds = counted.original.rounds
                for test in ours.failed.tests where counted.original.failures(of: test) > 0 {
                    shared.insert(test)
                    print(
                        "test fails beside the other failed tests in the original too, each in its own process, so it is no gap: "
                            + "\(test): the original failed \(counted.original.failures(of: test)) of \(rounds) rounds together, "
                            + "the fork \(counted.fork.failures(of: test)) of \(counted.fork.rounds)"
                    )
                }
            }
            for test in ours.pending.tests + ours.failed.tests where !shared.contains(test) {
                let isGap = ours.failed.tests.contains(test)
                let alongside = isGap && rounds > 0 ? ", and 0 of \(rounds) rounds beside the other failed tests" : ""
                print(
                    (isGap ? "test fails beside the other tests again, so it is a gap though it passes alone: " : "test failed beside the other tests once, and never again: ")
                        + "\(test): the fork failed \(isGap ? 2 : 1) of \(1 + ours.results(of: test)) runs, "
                        + "the original 0 of \(theirs.results(of: test))\(alongside)"
                )
            }
            let gaps = Rule::Rule.Fork.Oracle.Listing(tests: ours.failed.tests.filter { !shared.contains($0) })
            for failure in ours.failures where !gaps.failed([failure]).tests.isEmpty { Self.say(failure, in: texts) }
            return gaps
        }

        static func say(_ failure: Rule::Rule.Sweep.XUnit.Failure, in texts: [Swift.String]) {
            for error in Rule::Rule.Fork.Oracle.errors(of: failure, in: texts) { print("  \(failure.suite).\(failure.name) says: \(error)") }
        }
    }
#endif
