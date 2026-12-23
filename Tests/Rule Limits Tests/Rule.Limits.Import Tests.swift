#if Command
    import Rule
    import Rule_Limits
    import Testing

    @Suite struct `Rule.Limits.Import Tests` {
        @Test func `an import with a known line replaces the same import without one, and one without a line is kept`() {
            let findings = Rule.Limits.Import.findings([
                .init(.clock, target: "A Tests", place: nil),
                .init(.clock, target: "A Tests", place: .init(source: "Tests/A Tests/A.swift", line: 9)),
                .init(.sleep, target: "A Tests", place: nil),
            ])
            #expect(
                findings.map(\.description) == [
                    "S1\tA Tests\t-\tit sleeps: let the test advance a Clock.Test instead",
                    "S1\tA Tests\tTests/A Tests/A.swift:9\tit reads the real clock: give the code a Clock.Test",
                ]
            )
        }
    }
#endif
