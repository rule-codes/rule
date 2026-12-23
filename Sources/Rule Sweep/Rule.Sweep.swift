#if Command
    package import Rule

    extension Rule {
        package enum Sweep {}
    }

    extension Rule.Sweep {
        package static let defaults = "linux-default"
    }
#endif
