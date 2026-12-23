#if Command
    import Rule
    import Rule_Limits
    import Testing

    @Suite struct `Rule.Limits Tests` {
        @Test func `a runner without a test on this platform passes, and any other status is kept`() {
            #expect(Rule.Limits.status(69) == 0)
            #expect(Rule.Limits.status(0) == 0)
            #expect(Rule.Limits.status(1) == 1)
            #expect(Rule.Limits.status(152) == 152)
        }

        @Test func `a target is live by the end of its name`() {
            #expect(Rule.Limits.isLive(target: "PostgreSQL Live Tests"))
            #expect(!Rule.Limits.isLive(target: "PostgreSQL Tests"))
        }
    }
#endif
