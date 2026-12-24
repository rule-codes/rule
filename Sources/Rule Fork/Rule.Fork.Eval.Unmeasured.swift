#if Command
    package import JSON
    import Product_Macro
    internal import Rule

    extension Rule.Fork.Eval {
        @Memberwise
        package struct Unmeasured: Swift.Sendable, Swift.Hashable {
            package var suite: Swift.String
            package var reason: Swift.String
        }
    }

    extension Rule.Fork.Eval.Unmeasured {
        package var json: JSON { .object([("suite", .string(suite)), ("reason", .string(reason))]) }
    }
#endif
