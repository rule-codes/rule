#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Retire {
        @Suite struct Test {}
    }

    extension Rule.Application.Retire.Test {
        @Test
        func `retire with no build output refuses and deletes nothing`() {
            let command = Rule.Application.Retire(directories: ["."])
            #expect(throws: (any Swift.Error).self) { try command.outcome() }
        }
    }
#endif
