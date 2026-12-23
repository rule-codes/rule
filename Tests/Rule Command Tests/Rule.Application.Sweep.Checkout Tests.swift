#if Command
    import Rule
    import Testing

    @testable import Rule_Command

    extension Rule.Application.Sweep.Checkout {
        @Suite struct Test {
            @Test
            func `the branch is fetched when origin has it, and made new when it does not`() {
                let checkout = Rule.Application.Sweep.Checkout(directory: "work/sweeps", branch: "sweeps")
                #expect(
                    checkout.commands(remote: true) == [
                        ["fetch", "-q", "origin", "sweeps:refs/remotes/origin/sweeps"],
                        ["worktree", "add", "-q", "-B", "sweeps", "work/sweeps", "origin/sweeps"],
                    ]
                )
                #expect(checkout.commands(remote: false) == [["worktree", "add", "-q", "--orphan", "-b", "sweeps", "work/sweeps"]])
            }
        }
    }
#endif
