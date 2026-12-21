import File_System
import JSON
import Rule
import Rule_Composition
import Testing

@testable import Rule_Command

extension Rule.Application.Sweep.Plan {
    @Suite struct Test {
        @Test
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
    }
}
