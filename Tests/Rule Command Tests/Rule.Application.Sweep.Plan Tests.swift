#if Command
    import File_System
    import JSON
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Plan {
        @Suite struct Test {
            @Test
            func `a part tests no more repositories than most, also where its files leave room, and every one is tested once`() {
                let names = ["a", "b", "c", "d", "e"]
                let nodes = names.map { Rule.Composition.Plan.Node(name: $0, kind: .atom, files: 1, dependencies: []) }
                let plan = Rule.Composition.Plan(nodes: nodes, budget: 16000, most: 2, prefix: "macos")
                #expect(plan.parts.map(\.tested.count) == [2, 2, 1])
                #expect(plan.parts.flatMap(\.tested).sorted() == names)
            }

            @Test
            func `a macOS part has a limit on the repositories it tests, and a Linux part has none`() {
                #expect(Rule.Application.Sweep.Plan.most(for: "macos") == 100)
                #expect(Rule.Application.Sweep.Plan.most(for: "linux") == .max)
            }

            @Test(.timeLimit(.minutes(1)))
            func `a tested file that names no repository plans no part, and choose writes it with the lint id read from work`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-plan-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-plan-"))"
                try Rule.Application.Compose.make(work)
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.write("[]\n", at: "\(work)/heads.json")
                try Rule.Application.Compose.write("lint:1\n", at: "\(work)/lintid")
                var choose = Rule.Application.Sweep.Choose(work: work, only: [""], output: true)
                try await choose.run()
                #expect(choose.lintID == "lint:1")
                let tested = try Rule.Composition.text(at: try Rule.Application.Compose.path("\(work)/tested.txt"))
                #expect(tested.split(whereSeparator: \.isWhitespace).isEmpty)
                var plan = Rule.Application.Sweep.Plan(graph: "\(work)/graph.json", only: [""])
                plan.tested = "\(work)/tested.txt"
                plan.into = "\(work)/plan.json"
                try await plan.run()
                let written = try Rule.Composition.text(at: try Rule.Application.Compose.path("\(work)/plan.json"))
                let parsed = try JSON.parse(written)
                #expect(Rule.Composition.Plan(json: parsed).parts.isEmpty)
            }

            @Test(.timeLimit(.minutes(1)))
            func `a tested file that names no package gives the daily sweep no group and no result`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-groups-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-groups-"))"
                try Rule.Application.Compose.make(work)
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.write("\n", at: "\(work)/tested.txt")
                try Rule.Application.Compose.write("stale\n", at: "\(work)/results.jsonl")
                var groups = Rule.Application.Sweep.Groups(graph: "\(work)/graph.json", only: [""])
                groups.tested = "\(work)/tested.txt"
                groups.results = "\(work)/results.jsonl"
                groups.into = "\(work)/plan.json"
                try await groups.run()
                let written = try Rule.Composition.text(at: try Rule.Application.Compose.path("\(work)/plan.json"))
                #expect(Rule.Composition.Plan(json: try JSON.parse(written)).parts.isEmpty)
                #expect(try Rule.Composition.text(at: try Rule.Application.Compose.path("\(work)/results.jsonl")).isEmpty)
            }
        }
    }
#endif
