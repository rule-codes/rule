#if Command
    import File_System
    import Rule
    import Rule_Composition
    import Rule_Sweep
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Lint {
        @Suite struct Test {
            @Test
            func `the lines the source check says for the job's log are those of rule codes lint`() {
                let text = "target import edge: x\nrule codes lint: cannot read y\nrule codes ci source: clean (exit 0)\n"

                #expect(Rule.Application.Sweep.Lint.said(text) == ["rule codes lint: cannot read y"])
            }

            @Test(arguments: [("unimported product", true), ("target import edge", false)])
            func `a finding the dependency's sources can answer asks for the dependencies`(rule: Swift.String, asks: Swift.Bool) {
                let report =
                    #"{"measurements": [{"engine": "swift-linter", "verdict": {"state": "failed", "findings": [{"identifier": ""#
                    + rule + #""}]}}]}"#

                #expect(Rule.Application.Sweep.Lint.reading(report, root: "/work/lintfleet/a").needsDependencies == asks)
            }

            @Test
            func `a fork whose inventory row states no upstream says why no upstream traits are known`() throws {
                let inventory = try Rule::Rule.Inventory(
                    Swift.Array(#"{"placement": [{"repository": "rule-forks/a-b", "class": "fork"}]}"#.utf8)
                )
                let row = inventory["rule-forks/a-b"]

                let read = Rule.Application.Fork.standing(Rule::Rule.Repository.Standing(row, in: inventory), of: row, at: ".")

                #expect(read.standing.defaults == nil)
                #expect(read.line?.hasSuffix("for rule-forks/a-b") == true)
            }

            @Test(.timeLimit(.minutes(1)))
            func `a repository reached after the deadline has no line, as one the shard does not hold`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-lint-tests", key: "", suffix: "")
                let work = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-lint-"))"
                defer { Rule.Application.Sweep.remove(work) }
                try Rule.Application.Compose.make(work)
                try Rule.Application.Compose.write(#"{"shards": [["a", "b"]]}"#, at: "\(work)/lint.json")
                try Rule.Application.Compose.write(#"[{"name": "a", "sha": "aeddc88"}, {"name": "b", "sha": "3c905cd"}]"#, at: "\(work)/heads.json")
                try Rule.Application.Compose.write(#"{"placement": []}"#, at: "\(work)/placement.json")
                try Rule.Application.Compose.write(#"{"roles": []}"#, at: "\(work)/census-roles.json")

                try await Rule.Application.Sweep.Lint(
                    shard: 1,
                    work: work,
                    inventory: "\(work)/placement.json",
                    roles: "\(work)/census-roles.json",
                    deadline: 0
                ).lint()

                #expect(try Rule::Rule.Composition.text(at: File.Path("\(work)/lint-1.jsonl")).isEmpty)
                #expect(!File.System.Stat.exists(at: File.Path("\(work)/lintfleet/a")))
            }
        }
    }
#endif
