#if Command
    import File_System
    import Process
    import Product_Macro
    import Rule
    import Rule_Composition
    import Rule_Fork
    import Rule_Sweep

    extension Rule.Application.Fork.Oracle {
        @Memberwise
        struct Tested: Sendable {
            let whole: Whole
            let listing: Rule::Rule.Fork.Oracle.Listing
            var apart: Rule::Rule.Fork.Oracle.Apart
            var alone: Rule::Rule.Fork.Oracle.Listing
            var texts: [Swift.String]
        }
    }

    extension Rule.Application.Fork.Oracle.Tested {
        var reports: [Swift.String] { whole.reports + apart.reports }

        var unpassed: [Rule::Rule.Sweep.XUnit.Failure] { Rule::Rule.Sweep.XUnit.failures(in: reports) + apart.ended }

        var failures: [Rule::Rule.Sweep.XUnit.Failure] { alone.unfailed(unpassed) }

        var measured: Rule::Rule.Fork.Oracle.Listing { alone.failed(unpassed.filter { Rule::Rule.Fork.Oracle.isNamed($0, in: whole.spread) }) }

        var gaps: [Rule::Rule.Fork.Oracle.Gap] {
            guard case .exited = whole.status else { return [] }
            return apart.gaps(trap: Self.trap(in: whole.text, whole.status))
        }

        init(in directory: File.Directory, report: Swift.String, logs: Swift.String, silence: Swift.Int) async throws(Rule::Rule.Error) {
            let listed = try await Rule.Application.Compose().swift(
                ["test", "list", "--skip-build"],
                in: directory,
                log: "\(logs)test-list.log",
                timeout: .seconds(600)
            )
            guard case .exited(code: 0) = listed.status else {
                throw .process("swift test list ended \(listed.status); see \(logs)test-list.log")
            }
            let listing = Rule::Rule.Fork.Oracle.Listing(output: listed.text)
            let whole = try await Rule.Application.Fork.Oracle.Whole(in: directory, report: report, log: "\(logs)test.log", silence: silence)
            self.init(
                whole: whole,
                listing: listing,
                apart: .init(missing: listing.missing(in: whole.reports)),
                alone: .init(tests: []),
                texts: [whole.text]
            )
            guard case .exited = whole.status else { return }
            try await runApart(in: directory, logs: logs, silence: silence)
            try await runAlone(in: directory, logs: logs, silence: silence)
        }

        private mutating func runApart(in directory: File.Directory, logs: Swift.String, silence: Swift.Int) async throws(Rule::Rule.Error) {
            var number = 0
            while let part = apart.next {
                number += 1
                print("\(part.tests.count) tests without a result run apart")
                let run = try await Self.run(part, in: directory, named: "\(logs)apart-\(number)", silence: silence)
                var trap: Swift.String? = Self.trap(in: run.text, run.status)
                if case .exited(code: 0) = run.status { trap = nil }
                apart.take(reports: run.reports, trap: trap)
                texts.append(run.text)
            }
        }

        private mutating func runAlone(in directory: File.Directory, logs: Swift.String, silence: Swift.Int) async throws(Rule::Rule.Error) {
            let suspects = listing.failed(unpassed).tests.filter { !apart.ends($0) }
            guard suspects.count <= 50 else { return }
            for (number, test) in suspects.enumerated() {
                let single = Rule::Rule.Fork.Oracle.Listing(tests: [test])
                let isSpread = single.failures(message: "").contains { Rule::Rule.Fork.Oracle.isNamed($0, in: whole.spread) }
                for attempt in 1...(isSpread ? Rule::Rule.Fork.Oracle.Load.most : 1) {
                    let run = try await Self.run(single, in: directory, named: "\(logs)alone-\(number + 1)-\(attempt)", silence: silence)
                    texts.append(run.text)
                    guard case .exited(code: 0) = run.status else { continue }
                    let passed = single.passed(in: run.reports).tests
                    alone.tests += passed
                    if !passed.isEmpty { break }
                }
            }
        }

        private static func run(
            _ tests: Rule::Rule.Fork.Oracle.Listing,
            in directory: File.Directory,
            named name: Swift.String,
            silence: Swift.Int
        ) async throws(Rule::Rule.Error) -> Rule.Application.Fork.Oracle.Whole {
            try await .init(
                in: directory,
                report: "\(name).xml",
                log: "\(name).log",
                filters: tests.filters,
                silence: silence,
                timeout: 600
            )
        }

        static func trap(in text: Swift.String, _ status: Process.Status) -> Swift.String {
            Rule::Rule.Sweep.Reason(log: text).trap ?? "swift test ended \(status)"
        }
    }
#endif
