#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Skip {
        @Suite struct Test {
            static let now = 1_797_755_640

            @Test
            func `a sweep with no head moved and no lint owed is skipped, unless forced`() {
                let idle = Rule.Application.Sweep.Skip()
                let decision = idle.decide(owed: 0, moved: false, record: "r", started: nil, lastWhole: nil, now: Self.now, claimed: true)
                #expect(decision.skip)
                #expect(!decision.whole)
                #expect(decision.lines == ["No head moved since the last sweep (r)."])
                let forced = Rule.Application.Sweep.Skip(force: true)
                #expect(!forced.decide(owed: 0, moved: false, record: "r", started: nil, lastWhole: nil, now: Self.now, claimed: true).skip)
                #expect(!idle.decide(owed: 1, moved: false, record: "r", started: nil, lastWhole: nil, now: Self.now, claimed: true).skip)
            }

            @Test
            func `the first census sweep after the night's hour is whole, and waits when its claim is refused`() {
                let skip = Rule.Application.Sweep.Skip(census: true, night: 2, window: 20, every: 6)
                #expect(Rule.Application.Sweep.Claim.text(skip.night(now: Self.now)) == "2026-12-20T02:00:00Z")
                let before = (text: "2026-12-19T23:00:00Z", seconds: Rule.Application.Sweep.Claim.seconds("2026-12-19T23:00:00Z"))
                let whole = skip.decide(owed: 0, moved: true, record: "r", started: Self.now - 60, lastWhole: before, now: Self.now, claimed: true)
                #expect(whole.whole)
                #expect(!whole.skip)
                let waits = skip.decide(owed: 0, moved: true, record: "r", started: nil, lastWhole: nil, now: Self.now, claimed: false)
                #expect(!waits.whole)
                #expect(waits.skip)
            }

            @Test
            func `everything is measured in full when it never was, and again a week later`() {
                #expect(Rule.Application.Sweep.Skip.owesFull(last: nil, now: Self.now))
                #expect(!Rule.Application.Sweep.Skip.owesFull(last: Self.now - 6 * 86_400, now: Self.now))
                #expect(Rule.Application.Sweep.Skip.owesFull(last: Self.now - 7 * 86_400 + 3_600, now: Self.now))
            }

            @Test
            func `a narrow census sweep keeps to its window and its interval`() {
                let after = (text: "2026-12-20T03:00:00Z", seconds: Rule.Application.Sweep.Claim.seconds("2026-12-20T03:00:00Z"))
                let outside = Rule.Application.Sweep.Skip(census: true, night: 2, window: 20)
                let late = outside.decide(owed: 0, moved: true, record: "r", started: nil, lastWhole: after, now: Self.now, claimed: true)
                #expect(late.skip)
                #expect(late.lines == ["It is 8:00 UTC; this sweep starts from 20:00 to three hours later."])
                let inside = Rule.Application.Sweep.Skip(census: true, night: 2, window: 7, every: 6)
                #expect(inside.decide(owed: 0, moved: true, record: "r", started: Self.now - 3_600, lastWhole: after, now: Self.now, claimed: true).skip)
                #expect(!inside.decide(owed: 0, moved: true, record: "r", started: Self.now - 7 * 3_600, lastWhole: after, now: Self.now, claimed: true).skip)
            }
        }
    }
#endif
