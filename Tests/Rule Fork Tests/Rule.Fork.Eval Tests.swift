#if Command
    import JSON
    import Rule
    import Rule_Fork
    import Testing

    @Suite
    struct `Rule.Fork.Eval Tests` {
        @Test
        func `the report states the fork, its own code, each step and each measure`() {
            let report = Rule.Fork.Eval(
                subject: .init(repository: "rule-forks/a-b", revision: "0123abc", upstream: "https://example.com/a/b", matches: "1.0.0"),
                platform: "linux",
                declarations: 2,
                lines: 7,
                steps: [.init(name: "build", passed: true, seconds: 3), .init(name: "test", passed: false, seconds: 1, tests: 4)],
                measures: [.init(name: "parse", unit: "ns", value: 12)]
            )
            #expect(Swift.String(report.json["state"]) == "red")
            #expect(Swift.String(report.json["sha"]) == "0123abc")
            #expect(Swift.Int(report.json["lines"]) == 7)
            #expect((report.json["steps"].array ?? []).map { Swift.String($0["name"]) } == ["build", "test"])
            #expect((report.json["measures"].array ?? []).map { Swift.Int($0["value"]) } == [12])
        }

        @Test
        func `test counts add up over Swift Testing runs and take the largest XCTest total`() {
            let output = """
                Executed 2 tests, with 0 failures (0 unexpected) in 0.0 seconds
                Executed 5 tests, with 0 failures (0 unexpected) in 0.0 seconds
                ✔ Test run with 3 tests in 1 suite passed after 0.001 seconds.
                ✔ Test run with 4 tests in 1 suite passed after 0.001 seconds.
                """
            #expect(Rule.Fork.Eval.Step.tests(in: output) == 12)
            #expect(Rule.Fork.Eval.Step.tests(in: "nothing") == nil)
        }

        @Test
        func `only the benchmark executables of a manifest are benchmarks`() {
            let manifest = """
                let package = Package(name: "a", targets: [
                    .executableTarget(name: "Parse Benchmarks"),
                    .executableTarget(name: "Timed", path: "Benchmarks/Timed"),
                    .executableTarget(name: "tool"),
                    .target(name: "Benchmark"),
                ])
                """
            #expect(Rule.Fork.Eval.benchmarks(in: manifest) == ["Parse Benchmarks", "Timed"])
            #expect(Rule.Fork.Eval.executables(in: manifest) == ["Parse Benchmarks", "Timed", "tool"])
        }

        @Test
        func `a measure is a JSON line with a name, a unit and a value`() {
            let output = "building\n{\"name\":\"a\",\"unit\":\"ns\",\"value\":5}\n{\"name\":\"b\"}\n{broken\n"
            #expect(Rule.Fork.Eval.Measure.all(in: output) == [.init(name: "a", unit: "ns", value: 5)])
        }
    }
#endif
