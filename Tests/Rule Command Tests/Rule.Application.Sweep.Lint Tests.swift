import File_System
import Rule
import Rule_Composition
import Testing

@testable import Rule_Command

extension Rule.Application.Sweep.Lint {
    @Suite struct Test {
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
