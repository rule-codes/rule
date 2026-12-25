#if Command
    import File_System
    import JSON
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Checks {
        @Suite struct Test {
            @Test(.timeLimit(.minutes(1)))
            func `a repository reached after the deadline gets a notrun line for each check, and none is fetched`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-checks-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-checks-"))"
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.make(work)
                try Rule.Application.Compose.write(#"{"shards": [["a", "b"]]}"#, at: "\(work)/checks.json")
                try Rule.Application.Compose.write(
                    #"[{"name": "a", "sha": "aeddc88000000000000000000000000000000000"}, {"name": "b", "owner": "rule-interfaces", "sha": "3c905cd000000000000000000000000000000000"}]"#,
                    at: "\(work)/heads.json"
                )
                try Rule.Application.Compose.write("[]\n", at: "\(work)/graph.json")

                try await Rule.Application.Sweep.Checks(shard: 1, work: work, deadline: 0).check()

                for kind in ["allocations", "validate", "unused"] {
                    let text = try Rule::Rule.Composition.text(at: File.Path("\(work)/\(kind)-1.jsonl"))
                    let lines = try text.split(separator: "\n").map { try JSON.parse(Swift.String($0)) }
                    #expect(lines.map { Swift.String($0["name"]) } == ["a", "b"], "\(kind)")
                    #expect(lines.allSatisfy { Swift.String($0["state"]) == "notrun" }, "\(kind)")
                    #expect(lines.allSatisfy { Swift.String($0["detail"]) == Rule.Application.Sweep.Checks.late }, "\(kind)")
                    #expect(lines.map { Swift.String($0["owner"]) } == ["rule-codes", "rule-interfaces"], "\(kind)")
                }
                #expect(!File.System.Stat.exists(at: File.Path("\(work)/checkfleet/a")))
            }

            @Test(.timeLimit(.minutes(1)))
            func `the hidden-dependency count also writes the hop count of each repository, with the key of its build`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-hidden-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-hidden-"))"
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.make(work)
                try Rule.Application.Compose.write(#"{"shards": [["a", "b"]], "keys": {"a": "one", "b": "two"}}"#, at: "\(work)/hidden.json")
                try Rule.Application.Compose.write(
                    #"[{"name": "a", "sha": "aeddc88000000000000000000000000000000000"}, {"name": "b", "sha": "3c905cd000000000000000000000000000000000"}]"#,
                    at: "\(work)/heads.json"
                )
                try Rule.Application.Compose.write("[]\n", at: "\(work)/graph.json")

                try await Rule.Application.Sweep.Checks(shard: 1, work: work, hidden: true, deadline: 0).check()

                for kind in ["hidden", "hops"] {
                    let text = try Rule::Rule.Composition.text(at: File.Path("\(work)/\(kind)-1.jsonl"))
                    let lines = try text.split(separator: "\n").map { try JSON.parse(Swift.String($0)) }
                    #expect(lines.map { Swift.String($0["name"]) } == ["a", "b"], "\(kind)")
                    #expect(lines.map { Swift.String($0["key"]) } == ["one", "two"], "\(kind)")
                    #expect(lines.allSatisfy { Swift.String($0["state"]) == "notrun" }, "\(kind)")
                }
            }

            @Test(.timeLimit(.minutes(1)))
            func `the reports, not the checks, write the README line, also for a repository reached after the deadline`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-reports-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-reports-"))"
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.make(work)
                try Rule.Application.Compose.write(#"{"shards": [["a"]]}"#, at: "\(work)/checks.json")
                try Rule.Application.Compose.write(#"[{"name": "a", "sha": "aeddc88000000000000000000000000000000000"}]"#, at: "\(work)/heads.json")

                var reports = Rule.Application.Sweep.Reports(shard: 1, work: work, deadline: 0)
                try await reports.run()

                for kind in ["interface", "readme", "coverage", "laws", "conformances"] {
                    let text = try Rule::Rule.Composition.text(at: File.Path("\(work)/\(kind)-1.jsonl"))
                    let lines = try text.split(separator: "\n").map { try JSON.parse(Swift.String($0)) }
                    #expect(lines.map { Swift.String($0["name"]) } == ["a"], "\(kind)")
                    #expect(lines.allSatisfy { Swift.String($0["state"]) == "notrun" }, "\(kind)")
                }
            }

            #if !os(Windows)
                @Test(.timeLimit(.minutes(1)))
                func `a step the deadline passes is stopped with every process it started, and is late`() async throws {
                    let started = Swift.ContinuousClock.now
                    let ran = try await Rule.Application.Sweep.step(
                        ["sh", "-c", "sleep 40 & sleep 40; echo ended"],
                        until: started.advanced(by: .seconds(2))
                    )
                    #expect(ran.late)
                    #expect(!ran.out.contains("ended"))
                    #expect(Swift.ContinuousClock.now - started < .seconds(20))
                }

                @Test(.timeLimit(.minutes(1)))
                func `a step that ends before the deadline gives its output and is not late`() async throws {
                    let ran = try await Rule.Application.Sweep.step(
                        ["sh", "-c", "echo out; echo err >&2; exit 3"],
                        until: Swift.ContinuousClock.now.advanced(by: .seconds(30))
                    )
                    #expect(ran.code == 3)
                    #expect(ran.out == "out\n")
                    #expect(ran.err == "err\n")
                    #expect(!ran.late)
                }
            #endif
        }
    }
#endif
