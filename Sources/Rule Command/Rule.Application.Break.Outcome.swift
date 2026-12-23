#if Command
    import Rule
    import Rule_Break

    extension Rule.Application.Break {
        struct Outcome {
            var unnoticed: [Rule::Rule.Break] = []
            var refused: [Rule::Rule.Break] = []
            var noticed = 0
            var stopped = 0
            var builds = 0
            var building = Swift.Duration.zero
            var running = Swift.Duration.zero
        }
    }
#endif
