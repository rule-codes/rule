#if Command
    import Product_Macro
    package import Rule

    extension Rule.Fork.Closure {
        @Memberwise
        package struct Edge: Swift.Sendable, Swift.Hashable {
            package var upstream: Upstream
            package var need: Need
        }
    }
#endif
