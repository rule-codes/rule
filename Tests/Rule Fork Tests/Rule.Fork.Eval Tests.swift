#if Command
    import Git
    import JSON
    import Rule
    import Rule_Fork
    import Testing

    @Suite struct `Rule.Fork.Eval Tests` {
        typealias Measure = Rule.Fork.Eval.Measure
        typealias Amounts = Rule.Fork.Eval.Amounts
        typealias Harness = Rule.Fork.Eval.Harness
        typealias Reached = Rule.Fork.Eval.Reached
        typealias Listed = Rule.Fork.Eval.Suite

        static func measure(_ suite: Swift.String = "a", _ metric: Rule.Fork.Eval.Metric = .allocations, from before: Swift.Int, to after: Swift.Int) -> Measure {
            .init(suite: suite, metric: metric, before: before, after: after)
        }

        static func eval(_ measures: [Measure], load: Rule.Fork.Eval.Load = .tests) -> Rule.Fork.Eval {
            .init(
                subject: .init(repository: .init(owner: "o", name: "f"), revision: Git.Object.ID(rawValue: "b000000000000000000000000000000000000000")!, upstream: "u", matches: "1.0.0"),
                baseline: "a",
                platform: "linux",
                load: load,
                seconds: 9,
                measures: measures,
                unmeasured: [.init(suite: "z", reason: "the time was up")]
            )
        }

        @Test
        func `both sides stand in the report with the load they were given`() {
            let json = Self.eval([Self.measure(from: 10, to: 25)]).json
            #expect(json["sha"] == "b000000000000000000000000000000000000000")
            #expect(json["baseline"] == "a")
            #expect(json["load"] == "tests")
            #expect(json["measures"][0]["before"] == 10)
            #expect(json["measures"][0]["after"] == 25)
            #expect(json["unmeasured"][0]["reason"] == "the time was up")
        }

        @Test
        func `a gap is a count more than a twentieth above the original's, and time is never one`() {
            let eval = Self.eval([
                Self.measure("near", from: 100, to: 105), Self.measure("far", from: 100, to: 250), Self.measure("none", .instructions, from: 0, to: 3), Self.measure("slow", .wall, from: 1, to: 900),
                Self.measure("slow", .cpu, from: 1, to: 900), Self.measure("less", from: 100, to: 1),
            ])
            #expect(eval.gaps.map(\.suite) == ["none", "far"])
            #expect(eval.gaps.map(\.factor) == [3_000, 2_500])
            #expect(Measure.times(2_059) == "×2.05")
            #expect(Self.measure(from: 0, to: 0).factor == 1_000)
        }

        @Test
        func `a count above the lowest ratio census holds under the same load on the same platform is worse than reached`() {
            func row(_ suite: Swift.String, _ metric: Swift.String = "allocations", platform: Swift.String = "linux", load: Swift.String = "tests", reached: Swift.Int) -> JSON {
                .object([
                    ("suite", .string(suite)), ("metric", .string(metric)), ("platform", .string(platform)), ("load", .string(load)), ("reached", .number(reached)),
                ])
            }
            let held = JSON.object([
                (
                    "measures",
                    .array([
                        row("worse", reached: 1_200), row("same", reached: 2_000), row("mac", platform: "macos", reached: 1_000), row("load", load: "benchmarks", reached: 1_000),
                        row("time", "wall", reached: 1_000),
                        .object([("suite", "bare"), ("metric", "allocations"), ("platform", "linux")]),
                    ])
                )
            ])
            let reached = Reached(comparison: held, on: "linux", under: .tests)
            let found = reached.worse(in: [
                Self.measure("worse", from: 100, to: 200), Self.measure("same", from: 100, to: 209), Self.measure("mac", from: 100, to: 200), Self.measure("load", from: 100, to: 200),
                Self.measure("time", .wall, from: 100, to: 200), Self.measure("bare", from: 100, to: 200), Self.measure("new", from: 100, to: 200),
            ])
            #expect(found.map(\.measure.suite) == ["worse"])
            #expect(found.map(\.reached) == [1_200])
            #expect(Reached(comparison: .null, on: "linux", under: .tests).worse(in: [Self.measure(from: 1, to: 9)]).isEmpty)
        }

        @Test
        func `a benchmark that one side lacks, or a metric that one side lacks, is no measure`() {
            let before = ["a": Amounts([.allocations: 4, .instructions: 9]), "b": Amounts([.allocations: 1])]
            let after = ["a": Amounts([.allocations: 6]), "c": Amounts([.allocations: 1])]
            #expect(Measure.all(before: before, after: after) == [Self.measure(from: 4, to: 6)])
        }

        @Test
        func `a side with nothing above what a run of no test costs is no measure`() {
            let before = ["idle": Amounts([.allocations: 0, .cpu: 0, .wall: 0]), "short": Amounts([.allocations: 7, .instructions: 0, .cpu: 0, .wall: 5])]
            let after = ["idle": Amounts([.allocations: 9, .cpu: 4, .wall: 3]), "short": Amounts([.allocations: 6, .instructions: 8, .cpu: 2, .wall: 4])]
            #expect(Measure.all(before: before, after: after) == [Self.measure("short", from: 7, to: 6), Self.measure("short", .wall, from: 5, to: 4)])
            #expect(Measure.all(before: ["none": Amounts([.allocations: 0, .cpu: 3])], after: ["none": Amounts([.allocations: 0, .cpu: 2])]).map(\.metric) == [.allocations, .cpu])
        }

        @Test
        func `the counts of every process of a run are added, less what a run of nothing costs`() throws {
            let run = "{\"allocations\":50,\"instructions\":0,\"cpu\":9,\"wall\":8}\nnoise\n{\"allocations\":30,\"instructions\":0,\"cpu\":1,\"wall\":2}\n"
            let amounts = try #require(Amounts(probe: run))
            #expect(amounts.values == [.allocations: 80, .cpu: 10, .wall: 10])
            #expect(amounts.less(.init([.allocations: 20, .wall: 30])).values == [.allocations: 60, .wall: 0])
            #expect(amounts.less(.init([.allocations: 20]), over: 20).values == [.allocations: 3])
            #expect(Amounts(probe: "nothing") == nil)
        }

        @Test
        func `valgrind's counts of a program and its children are added`() {
            let said = "==7== I refs:        194,071\n==5== D refs: 9\n==5== I   refs:      68,180\n"
            #expect(Amounts.instructions(valgrind: said) == 262_251)
            #expect(Amounts.instructions(valgrind: "valgrind: the 'impossible' happened:") == nil)
        }

        @Test
        func `package-benchmark's thresholds and swift-collections-benchmark's results are read`() {
            let thresholds = "{\n \"cpuTotal\" : 11, \"mallocBytesCount\" : 7, \"mallocCountTotal\" : 0, \"wallClock\" : 12\n}"
            #expect(Amounts(thresholds: thresholds)?.values == [.allocations: 0, .cpu: 11, .wall: 12])
            let results = "{\"version\":1,\"tasks\":[{\"results\":{\"1024\":[[0,17562842132000000],[0,9000000000]]},\"title\":\"a\"}]}"
            #expect(Amounts.nanoseconds(collections: results) == 9)
        }

        @Test
        func `a manifest's benchmark targets are found with what runs them`() {
            func manifest(_ dependency: Swift.String, _ targets: Swift.String) -> Swift.String {
                "let package = Package(name: \"a\", dependencies: [\(dependency)], targets: [\(targets)])"
            }
            let timed = Harness.found(
                in: manifest(
                    ".package(url: \"https://github.com/ordo-one/package-benchmark.git\", from: \"1.0.0\")",
                    ".executableTarget(name: \"Coding\", dependencies: [.product(name: \"Benchmark\", package: \"package-benchmark\")]), .executableTarget(name: \"tool\")"
                )
            )
            #expect(timed?.harness == .benchmark)
            #expect(timed?.targets == ["Coding"])
            let collections = Harness.found(
                in: manifest(".package(url: \"https://github.com/apple/swift-collections-benchmark\", from: \"0.0.2\")", ".executableTarget(name: \"benchmark\")")
            )
            #expect(collections?.harness == .collections)
            let plain = Harness.found(in: manifest("", ".executableTarget(name: \"Timed\", path: \"Benchmarks/Timed\"), .executableTarget(name: \"tool\")"))
            #expect(plain?.harness == .plain)
            #expect(plain?.targets == ["Timed"])
            #expect(Harness.found(in: manifest("", ".target(name: \"Benchmark\"), .executableTarget(name: \"tool\")")) == nil)
        }

        @Test(arguments: [
            ("platforms: [.macOS(.v14)], x", "platforms: [.macOS(\"15.0\")], x"),
            ("platforms: [.iOS(.v13), .macOS(\"13.3\")]", "platforms: [.iOS(.v13), .macOS(\"15.0\")]"),
            ("name: \"a\"", "name: \"a\""),
        ])
        func `a benchmark package asks for the macOS that package-benchmark needs`(manifest: Swift.String, raised: Swift.String) {
            #expect(Harness.raised(manifest) == raised)
        }

        @Test
        func `only the tasks on a type that the original declares are measured`() {
            let listed = "Deque<Int> append\nstd::vector push_back\nArray<Int> append\nBitSet insert\n"
            #expect(Harness.tasks(listed, of: ["public struct Deque<Element> {}", "struct BitSet: Sendable {}", "extension Array {}"]) == ["Deque<Int> append", "BitSet insert"])
        }

        @Test
        func `instructions are counted of the slowest task first, and of each task census holds a count of`() {
            let held = JSON.object([
                ("measures", .array([.object([("suite", "known"), ("metric", "instructions"), ("platform", "linux"), ("load", "benchmarks"), ("reached", 1_000)])]))
            ])
            let measures = [
                Self.measure("known", .wall, from: 10, to: 9), Self.measure("near", .wall, from: 10, to: 12), Self.measure("slow", .wall, from: 10, to: 20),
                Self.measure("slowest", .wall, from: 10, to: 90), Self.measure("many", from: 1, to: 9),
            ]
            #expect(Measure.slower(measures, known: .init(comparison: held, on: "linux", under: .benchmarks)) == ["slowest", "slow", "known"])
        }

        @Test
        func `each suite of the listed tests is measured by itself, in the library that runs it`() {
            let listed = """
                Building for production...
                A_Tests.Coding/testDecode
                A_Tests.Coding/testEncode
                A_Tests.Suite/works()
                A_Tests.Suite/`a name of words`()
                A_Tests.alone()
                Build complete! (0.1s)
                """
            let suites = Listed.all(listed: listed)
            #expect(suites == [.init(name: "A_Tests.Coding", library: .xctest), .init(name: "A_Tests.Suite", library: .testing), .init(name: "A_Tests", library: .testing)])
            #expect(suites.map(\.module) == ["A_Tests", "A_Tests", "A_Tests"])
            #expect(suites[1].pattern == "^A_Tests\\.Suite/")
            #expect(suites[2].pattern == "^A_Tests\\.[^/]+\\(")
        }
    }
#endif
