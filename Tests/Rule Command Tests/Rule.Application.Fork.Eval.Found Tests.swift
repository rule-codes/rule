#if Command
    import Rule
    import Rule_Fork
    import Testing

    @testable import Rule_Command

    @Suite struct `Rule.Application.Fork.Eval.Found Tests` {
        @Test
        func `a benchmark that the time did not reach leaves what was measured before it`() {
            let found = Rule.Application.Fork.Eval.Found([
                ("a", .success(.init([.allocations: 4])), .success(.init([.allocations: 6]))),
                ("b", .success(.init([.allocations: 4])), .failure(.process("the time was up"))),
                ("c", .failure(.process("the time was up")), .success(.init())),
            ])
            #expect(found.measures == [.init(suite: "a", metric: .allocations, before: 4, after: 6)])
            #expect(found.unmeasured.map(\.suite) == ["b", "c"])
            #expect(found.unmeasured.map(\.reason).allSatisfy { $0.contains("the time was up") })
        }
    }
#endif
