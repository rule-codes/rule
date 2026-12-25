#if Command
    import Rule
    import Rule_Break
    import Rule_Limits

    extension Rule.Application.Break {
        struct Outcome {
            var unnoticed: [Rule::Rule.Break] = []
            var reasoned: [(Rule::Rule.Break, Swift.String)] = []
            var stale: [Swift.String] = []
            var unsteady: [(Rule::Rule.Limits.Test, Rule.Application.Test.Limits.Configuration)] = []
            var refused: [Rule::Rule.Break] = []
            var noticed = 0
            var stopped = 0
            var builds = 0
            var building = Swift.Duration.zero
            var running = Swift.Duration.zero
            var debug = (noticed: 0, builds: 0, building: Swift.Duration.zero, running: Swift.Duration.zero)
        }
    }
#endif
