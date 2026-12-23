#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Keep {
        @Suite struct Test {
            @Test
            func `a commit names its author and subject, and a body only when there is one`() {
                let plain = Rule.Application.Sweep.Keep(message: "The linux sweep", name: "A", email: "a@example.com")
                #expect(plain.commit() == ["-c", "user.name=A", "-c", "user.email=a@example.com", "commit", "-q", "-m", "The linux sweep"])
                let bodied = Rule.Application.Sweep.Keep(message: "The linux sweep", body: "run 1", name: "A", email: "a@example.com")
                #expect(bodied.commit().suffix(2) == ["-m", "run 1"])
            }
        }
    }
#endif
