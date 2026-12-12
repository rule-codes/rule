import GitHub
import JSON
import Rule
import Rule_Composition
import Testing

@testable import Rule_Sweep

@Suite struct `Rule.Sweep.Reports Tests` {
    let sha = "000000000000000000000000000000000000000a"

    @Test func `the coverage line takes the package line's state and counts`() {
        let output = """
            {"target":"A","function":"f()","file":"Sources/A/A.swift","line":3,"count":0,"state":"never executed"}
            {"package":"A","state":"red","functions":40,"executed":37,"never executed":3,"absent":0,"lines":200,"lines executed":180,"tests passed":true}
            """
        let line = Rule.Sweep.Reports.coverage(name: "a", sha: sha, status: 1, output: output, error: "")
        #expect(String(line["state"]) == "red")
        #expect(String(line["detail"]) == "3 of 40 functions never ran; 180 of 200 lines ran")
        let excepted = Rule.Sweep.Reports.coverage(name: "a", sha: sha, status: 0, output: #"{"package":"A","state":"excepted","functions":0}"#, error: "")
        #expect(String(excepted["detail"]) == "no public function")
    }

    @Test func `a command that could not run gives notrun with its first error`() {
        let line = Rule.Sweep.Reports.conformances(name: "a", sha: sha, status: 2, output: "", error: "\nrule codes conformances: Package.swift names no package\n")
        #expect(String(line["state"]) == "notrun")
        #expect(String(line["detail"]) == "rule codes conformances: Package.swift names no package")
        let silent = Rule.Sweep.Reports.coverage(name: "a", sha: sha, status: 137, output: "", error: "")
        #expect(String(silent["detail"]) == "rule codes coverage --json ended with 137")
    }

    @Test func `the conformances line counts the findings, and the interface line the last thing census said`() {
        let output = #"{"package":"A","state":"red","types":12,"possible and missing":2,"declared and inferred":1,"unknown":0,"absent":0}"#
        let line = Rule.Sweep.Reports.conformances(name: "a", sha: sha, status: 1, output: output, error: "")
        #expect(String(line["detail"]) == "12 types: 2 possible and missing, 1 declared and inferred, 0 not asked")
        let read = Rule.Sweep.Reports.interface(name: "a", sha: sha, status: 0, error: "Building\nrule-codes/a: 41 symbols in 2 modules\n")
        #expect(String(read["state"]) == "green")
        #expect(String(read["detail"]) == "rule-codes/a: 41 symbols in 2 modules")
        #expect(String(Rule.Sweep.Reports.interface(name: "a", sha: sha, status: 1, error: "")["state"]) == "notrun")
    }

    @Test func `the settings are green only when main and the tags are protected and both features are on`() throws {
        let rules = [GitHub.Ruleset.Rule(type: "deletion", ruleset: 1), GitHub.Ruleset.Rule(type: "non_fast_forward", ruleset: 1)]
        let rulesets = [
            GitHub.Ruleset(id: 1, name: "main", target: "branch", enforcement: "active"),
            GitHub.Ruleset(id: 2, name: "tags", target: "tag", enforcement: "evaluate"),
        ]
        let settings = Rule.Sweep.Settings(
            rules: rules,
            rulesets: rulesets,
            reporting: .init(isEnabled: true),
            security: .init(isScanning: false)
        )
        #expect(settings == .init(main: true, tags: false, reporting: true, scanning: false))
        let line = settings.line(name: "a", sha: sha)
        #expect(String(line["state"]) == "red")
        #expect(String(line["detail"]) == "tags are not protected, secret scanning is off")
        let whole = Rule.Sweep.Settings(main: true, tags: true, reporting: true, scanning: true).line(name: "a", sha: sha)
        #expect(String(whole["state"]) == "green")
        #expect(!Rule.Sweep.Settings(rules: [], rulesets: rulesets, reporting: .init(isEnabled: true), security: nil).main)
    }

    @Test func `a slice holds every n-th name of the sorted list, and the slices hold every name once`() {
        let names = ["e", "a", "d", "b", "c"]
        #expect(Rule.Sweep.Settings.slice(names, number: 1, of: 2) == ["b", "d"])
        #expect(Rule.Sweep.Settings.slice(names, number: 26, of: 2) == ["a", "c", "e"])
        #expect(Rule.Sweep.Settings.slice(names, number: 7, of: 1) == ["a", "b", "c", "d", "e"])
    }

    @Test func `a device platform builds the scheme of the whole package, and admits a package for apple`() {
        let many = #"{"workspace":{"name":"a","schemes":["A","A Tests","a-Package"]}}"#
        #expect(Rule.Sweep.Device.scheme(listed: "Resolving packages\n" + many) == "a-Package")
        #expect(Rule.Sweep.Device.scheme(listed: #"{"workspace":{"schemes":["A"]}}"#) == "A")
        #expect(Rule.Sweep.Device.scheme(listed: #"{"workspace":{"schemes":["A","B"]}}"#) == nil)
        #expect(Rule.Sweep.Device.visionos.destination == "visionOS")
        typealias Node = Rule.Composition.Plan.Node
        let nodes: [Node] = [
            .init(name: "a", kind: .atom, files: 3, dependencies: []),
            .init(name: "b", kind: .atom, files: 3, dependencies: [], platforms: ["apple", "linux"]),
            .init(name: "c", kind: .atom, files: 3, dependencies: [], platforms: ["linux"]),
        ]
        let groups = Rule.Sweep.Groups(nodes: nodes, platform: "ios", budget: 100, most: 4)
        #expect(groups.parts.first?.tested == ["a", "b"])
        #expect(groups.excepted == [.init(name: "c", detail: "its inventory row names platforms without ios: linux")])
    }
}
