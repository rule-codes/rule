#if Command
    import Rule
    import Rule_Limits
    import Testing

    @Suite struct `Rule.Limits.Verdict Tests` {
        static func verdict(_ costs: (wall: Swift.Int, processor: Swift.Int)...) -> Rule.Limits.Verdict? {
            .init(costs.map { .init(wall: .milliseconds($0.wall), processor: .milliseconds($0.processor)) })
        }

        @Test func `one rerun under the limit by the clock passes the test`() {
            #expect(Self.verdict((400, 390), (199, 190)) == nil)
        }

        @Test func `a test is judged on its lowest processor time`() {
            #expect(Self.verdict((400, 390), (300, 250), (350, 340)) == .slow(.milliseconds(250)))
            #expect(Self.verdict((300, 200)) == nil)
        }

        @Test func `under half the limit in processor time it waits, from half to the limit it passes`() {
            #expect(Self.verdict((300, 99)) == .waits(wall: .milliseconds(300), processor: .milliseconds(99)))
            #expect(Self.verdict((300, 100)) == nil)
            #expect(Self.verdict((300, 200)) == nil)
            #expect(Self.verdict((300, 201)) == .slow(.milliseconds(201)))
        }
    }
#endif
