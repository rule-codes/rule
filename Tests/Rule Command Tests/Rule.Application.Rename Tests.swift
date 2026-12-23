#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    @Suite
    struct `Rule.Application.Rename Tests` {
        @Test
        func `an argument that is no directory is refused, not an end of the run`() throws {
            let rename = Rule.Application.Rename(directories: ["/nonexistent/checkout"])
            #expect(try rename.outcome() == 1)
        }
    }
#endif
