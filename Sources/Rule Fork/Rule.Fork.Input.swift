#if Command
    internal import Rule

    extension Rule.Fork {
        package enum Input {}
    }

    extension Rule.Fork.Input {
        package static let folder = "Tests/Same Input"

        package static let message = "another message"

        package static let before = "another result before a refusal"

        static let separator = " | "

        package static let checked = 10_000
    }
#endif
