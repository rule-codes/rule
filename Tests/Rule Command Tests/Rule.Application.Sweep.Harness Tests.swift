#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Harness {
        @Suite struct Test {
            @Test
            func `renames given in place of a file are one a line`() {
                #expect(Rule.Application.Sweep.Harness.renames("module: A => B; product: C => D") == "module: A => B\nproduct: C => D\n")
                #expect(Rule.Application.Sweep.Harness.renames("work/map.txt") == nil)
                #expect(Rule.Application.Sweep.Harness.renames("") == nil)
            }
        }
    }
#endif
