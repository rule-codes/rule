#if Command
    import Rule
    import Rule_Reason
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Reasons Tests` {
        @Test func `a command reads its own claims, and an absent default file holds no reasons`() throws {
            let root = "/tmp/rule-reasons-\(Swift.UInt.random(in: 0...Swift.UInt.max))"
            defer { Rule.Application.Sweep.remove(root) }
            try Rule.Application.Compose.make("\(root)/Tests")
            #expect(try Rule.Application.Reasons.read(Rule::Rule.Reason.file, in: root, claims: Rule::Rule.Reason.Claim.traps).isEmpty)
            #expect(throws: Rule::Rule.Error.self) {
                try Rule.Application.Reasons.read("other.json", in: root, claims: Rule::Rule.Reason.Claim.traps)
            }
            let text = """
                [{"place": "p", "digest": "ab", "claim": "safe", "reason": "r", "writer": 1},
                 {"place": "q", "digest": "cd", "claim": "lock", "reason": "s", "writer": 1}]
                """
            try Rule.Application.Compose.write(text, at: "\(root)/\(Rule::Rule.Reason.file)")
            let read = try Rule.Application.Reasons.read(Rule::Rule.Reason.file, in: root, claims: Rule::Rule.Reason.Claim.traps)
            #expect(read.map(\.text) == ["r"])
            #expect(
                Rule.Application.Reasons.lines(.init(read, at: [.init(name: "p", digest: "ab")]), json: false)
                    == ["reason that does not count\tp\tab\tno other job read it\tr", "reasons that count: 0; that do not: 1 (1: no other job read it)"]
            )
        }
    }
#endif
