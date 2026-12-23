#if Command
    import Rule

    extension Rule.Application.Workspace {
        struct Outcome: Sendable, Equatable {
            var members = 0
            var builds = 0
            var tests = 0
            var files: [Swift.String] = []
            var notes: [Swift.String] = []
        }
    }
#endif
