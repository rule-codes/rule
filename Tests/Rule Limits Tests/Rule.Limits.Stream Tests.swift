#if Command
    import JSON
    import Rule
    import Rule_Limits
    import Testing

    @Suite struct `Rule.Limits.Stream Tests` {
        static func test(_ name: Swift.String, line: Swift.Int) throws -> JSON {
            try JSON.parse(
                #"{"kind":"test","payload":{"id":"A.\#(name)()/A Tests.swift:\#(line):6","kind":"function","name":"\#(name)()","#
                    + #""sourceLocation":{"_filePath":"/kit/Tests/A Tests/A Tests.swift","line":\#(line)}},"version":0}"#
            )
        }

        static func event(_ kind: Swift.String, _ name: Swift.String, line: Swift.Int, at instant: Swift.Double) throws -> JSON {
            try JSON.parse(
                #"{"kind":"event","payload":{"kind":"\#(kind)","testID":"A.\#(name)()/A Tests.swift:\#(line):6","#
                    + #""instant":{"absolute":\#(instant)}},"version":0}"#
            )
        }

        @Test func `a test's time is from its start to its end, and the test without an end is the one that ran`() throws {
            let stream = Rule.Limits.Stream(
                [
                    try Self.test("one", line: 3), try Self.test("two", line: 7),
                    try Self.event("testStarted", "one", line: 3, at: 10), try Self.event("testEnded", "one", line: 3, at: 10.25),
                    try Self.event("testStarted", "two", line: 7, at: 11),
                ],
                root: "/kit"
            )
            #expect(stream.ended.map(\.wall) == [.milliseconds(250)])
            #expect(stream.ended.map(\.test.place) == [.init(source: "Tests/A Tests/A Tests.swift", line: 3)])
            #expect(stream.running?.name == "two()")
        }

        @Test func `a test with an issue failed, and one with a known issue did not`() throws {
            let issue = { (name: Swift.String, line: Swift.Int, isKnown: Swift.Bool) throws in
                try JSON.parse(
                    #"{"kind":"event","payload":{"kind":"issueRecorded","testID":"A.\#(name)()/A Tests.swift:\#(line):6","#
                        + #""issue":{"isKnown":\#(isKnown)},"instant":{"absolute":1}},"version":0}"#
                )
            }
            let records = [try Self.test("one", line: 3), try Self.test("two", line: 7), try issue("one", 3, false), try issue("two", 7, true)]
            #expect(Rule.Limits.Stream(records, root: "/kit").failed.map(\.name) == ["one()"])
        }

        @Test func `no test runs once the last one ended`() throws {
            let records = [
                try Self.test("one", line: 3), try Self.event("testStarted", "one", line: 3, at: 1), try Self.event("testEnded", "one", line: 3, at: 2),
            ]
            #expect(Rule.Limits.Stream(records, root: "/kit").running == nil)
        }
    }
#endif
