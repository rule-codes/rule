#if Command
    internal import Rule

    extension Rule.Trap {
        package struct Declaration {
            package let usr: Swift.String
            package let name: Swift.String
            package let module: Swift.String
            package let own: Swift.Bool
            var requirement = false
            var overridable = false
            var unowned = false
            var mutableClosure = false
        }
    }
#endif
