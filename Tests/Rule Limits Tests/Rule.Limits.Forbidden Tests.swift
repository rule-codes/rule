#if Command
    import Rule
    import Rule_Limits
    import Testing

    @Suite struct `Rule.Limits.Forbidden Tests` {
        @Test(arguments: [
            ("$sScTss5NeverORszABRs_rlE5sleep5until9tolerance5clocky7InstantQyd___8DurationQyd__Sgqd__tYaKs5ClockRd__lFZ", Rule.Limits.Forbidden.sleep),
            ("usleep", .sleep),
            ("$ss15ContinuousClockVABycfC", .clock),
            ("$ss15ContinuousClockV7InstantV3nowADvgZ", .clock),
            ("$ss15SuspendingClockV3nowAB7InstantVvg", .clock),
            ("$s8Dispatch0A4TimeV3nowACyFZ", .clock),
            ("$s20FoundationEssentials4DateVACycfC", .date),
            ("$s20FoundationEssentials4UUIDVACycfC", .random),
            ("swift_stdlib_random", .random),
            ("socket", .socket),
            ("$s10Foundation7ProcessCACycfc", .process),
            ("posix_spawn", .process),
        ])
        func `a symbol of the clock, a sleep, the date, chance, a socket or a process is forbidden`(symbol: Swift.String, kind: Rule.Limits.Forbidden) {
            #expect(Rule.Limits.Forbidden(symbol: symbol) == kind)
        }

        @Test(arguments: [
            "$ss15ContinuousClockV7InstantVMa", "$ss15ContinuousClockVMa", "$ss15ContinuousClockV7InstantV8advanced2byADs8DurationV_tF",
            "$sSi6random2in5usingS2iSnySiG_xztSGRzlFZ", "$s4Kit5sleepyyF", "memcpy", "swift_retain",
        ])
        func `a clock's type, a seeded generator and a package's own names are allowed`(symbol: Swift.String) {
            #expect(Rule.Limits.Forbidden(symbol: symbol) == nil)
        }
    }
#endif
