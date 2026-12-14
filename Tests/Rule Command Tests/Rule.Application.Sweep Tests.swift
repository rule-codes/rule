import File_System
import Rule
import Testing

@testable import Rule_Command

extension Rule.Application.Sweep {
    @Suite struct Test {
        @Test
        func `a head is read with the organization that holds it, and one that names none is of rule-codes`() throws {
            let anchor = try File.Path.Temporary.deterministic(prefix: "rule-sweep-heads-tests", key: "", suffix: "")
            let file = "\(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-sweep-heads-")).json"
            try Rule.Application.Compose.write(
                """
                [{"name": "cloudflare", "owner": "rule-interfaces", "sha": "aeddc88"}, {"name": "json", "sha": "3c905cd"}]
                """,
                at: file
            )
            defer { Rule.Application.Sweep.remove(file) }
            let heads = try Rule.Application.Sweep.heads(file)
            #expect(heads["cloudflare"] == .init(sha: "aeddc88", owner: "rule-interfaces"))
            #expect(heads["json"] == .init(sha: "3c905cd", owner: "rule-codes"))
        }
    }
}
