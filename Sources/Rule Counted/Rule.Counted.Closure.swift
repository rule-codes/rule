#if Command
    internal import Rule

    extension Rule.Counted {
        package struct Closure: Sendable, Hashable {
            package let arity: Swift.Int
            package let result: Swift.String
        }
    }
#endif
