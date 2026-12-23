#if Command
    import JSON
    import Rule
    import Rule_Composition
    import Testing

    @testable import Rule_Sweep

    extension Rule.Sweep.Owed {
        @Suite struct Test {
            @Test
            func `what did not run for lack of time is owed, and nothing else`() throws {
                let record = try JSON.parse(
                    #"""
                    {"results": [
                    {"name": "a", "state": "notrun", "detail": "the part's time ran out before its tests ran alone"},
                    {"name": "b", "state": "notrun", "detail": "the group's deadline came during build"},
                    {"name": "c", "state": "notrun", "detail": "its part (windows-39) ended without a result"},
                    {"name": "d", "state": "notrun", "detail": "the resolve needed the network and failed: "},
                    {"name": "e", "state": "red", "detail": "a test fails: its tests did not end within 1800 s"},
                    {"name": "f", "state": "green", "detail": "its tests pass"}
                    ]}
                    """#
                )
                #expect(Rule.Sweep.Owed(record: record).names == ["a", "b", "c"])
            }

            @Test
            func `the parts that hold what is owed come first, and it first in each`() {
                let parts: [Rule.Composition.Plan.Part] = [
                    .init(id: "macos-1", tested: ["a", "b"], members: ["a", "b"], files: 2),
                    .init(id: "macos-2", tested: ["c", "d", "e"], members: ["c", "d", "e"], files: 3),
                ]
                let ordered = Rule.Composition.Plan.Part.first(["d", "e"], in: parts)
                #expect(ordered.map(\.id) == ["macos-2", "macos-1"])
                #expect(ordered.map(\.tested) == [["d", "e", "c"], ["a", "b"]])
                #expect(Rule.Composition.Plan.Part.first([], in: parts) == parts)
            }

            @Test
            func `a narrow sweep tests what is owed, though its head did not move`() {
                let tested = Rule.Sweep.Choice.Tested(
                    heads: ["a": "1", "b": "1"],
                    names: ["a", "b"],
                    dependencies: [:],
                    state: .object([("heads", .object([("a", .string("1")), ("b", .string("1"))]))]),
                    owed: ["b"]
                )
                #expect(tested.names == ["b"])
            }
        }
    }
#endif
