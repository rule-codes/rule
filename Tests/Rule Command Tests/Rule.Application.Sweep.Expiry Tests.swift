#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Expiry {
        @Suite struct Test {
            @Test
            func `a token warns from 30 days before its day and fails from that day on`() {
                #expect(Rule.Application.Sweep.Expiry.verdict(expires: 100, today: 69) == .valid(left: 31))
                #expect(Rule.Application.Sweep.Expiry.verdict(expires: 100, today: 70) == .expiring(left: 30))
                #expect(Rule.Application.Sweep.Expiry.verdict(expires: 100, today: 99) == .expiring(left: 1))
                #expect(Rule.Application.Sweep.Expiry.verdict(expires: 100, today: 100) == .expired)
                #expect(Rule.Application.Sweep.Expiry.verdict(expires: 100, today: 140) == .expired)
            }
        }
    }
#endif
