#if Command
    internal import Rule

    extension Rule.Composition {
        package enum Deprecations: Swift.Sendable {
            case stated
            case warnings
        }
    }
#endif
