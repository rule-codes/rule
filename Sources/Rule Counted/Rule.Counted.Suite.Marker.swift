#if Command
    internal import Rule

    extension Rule.Counted.Suite {
        package enum Marker {}
    }

    extension Rule.Counted.Suite.Marker {
        package static let counted = "counted"
        package static let grown = "grown"
        package static let timedOut = "timedout"
    }
#endif
