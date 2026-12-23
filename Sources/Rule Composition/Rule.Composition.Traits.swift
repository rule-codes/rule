#if Command
    internal import Rule

    extension Rule.Composition {
        package enum Traits: Swift.Sendable {
            case declared
            case defaults
        }
    }
#endif
