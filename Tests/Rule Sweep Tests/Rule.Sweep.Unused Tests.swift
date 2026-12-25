#if Command
    import Git
    import JSON
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Sweep

    @Suite struct `Rule.Sweep.Unused Tests` {
        let sha = Git.Object.ID(rawValue: "000000000000000000000000000000000000000a")

        @Test func `the dependents are the repositories of the graph that name the repository, sorted`() {
            let graph: [Rule.Composition.Plan.Node] = [
                .init(name: "a", kind: nil, files: 1, dependencies: []),
                .init(name: "c", kind: nil, files: 1, dependencies: ["a", "b"]),
                .init(name: "b", kind: nil, files: 1, dependencies: ["a"]),
                .init(name: "d", kind: nil, files: 1, dependencies: ["b"]),
            ]
            #expect(Rule.Sweep.Unused.dependents(of: "a", in: graph) == ["b", "c"])
            #expect(Rule.Sweep.Unused.dependents(of: "d", in: graph).isEmpty)
        }

        @Test func `the line counts the unused names from the package line`() {
            let output = """
                {"module":"A","symbol":"A.f()","kind":"method","word":"f","state":"unused","dependents":[]}
                {"package":"a","dependents":["b","c"],"symbols":4,"unused symbols":1,"names":3,"unused names":1}
                """
            let line = Rule.Sweep.Unused.line(name: "a", sha: sha, status: 0, output: output, error: "")
            #expect(String(line["state"]) == "green")
            #expect(String(line["detail"]) == "1 of 3 public names used by none of 2 dependents")
            #expect(Int(line["unused names"]) == 1)
            let short = Rule.Sweep.Unused.line(name: "a", sha: sha, status: 0, output: output, error: "", missing: 2)
            #expect(String(short["detail"]) == "1 of 3 public names used by none of 2 dependents; 2 dependents not fetched")
        }

        @Test func `a run that printed no package line is notrun with its first error`() {
            let line = Rule.Sweep.Unused.line(name: "a", sha: sha, status: 2, output: "", error: "\nrule codes unused: Package.swift names no package\n")
            #expect(String(line["state"]) == "notrun")
            #expect(String(line["detail"]) == "rule codes unused: Package.swift names no package")
            let silent = Rule.Sweep.Unused.line(name: "a", sha: sha, status: 0, output: "{\"module\":\"A\"}", error: "")
            #expect(String(silent["detail"]) == "rule codes unused --json ended with 0")
        }
    }
#endif
