#if Command
    import Rule
    import Rule_Limits
    import Testing

    @Suite struct `Rule.Limits.Cost Tests` {
        @Test func `the last line's user and system time are added`() {
            #expect(Rule.Limits.Cost.processor("0.021 0.017\n") == .milliseconds(38))
            #expect(Rule.Limits.Cost.processor("bash: line 3: 7 CPU time limit exceeded\n2.002 0.001\n") == .milliseconds(2003))
            #expect(Rule.Limits.Cost.processor("") == nil)
        }
    }
#endif
