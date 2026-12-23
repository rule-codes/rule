#if Command
    import Product_Macro

    extension Rule.Source.Engine.Process {
        @Memberwise
        package struct Result: Sendable {
            package let status: Swift.Int32
            package let output: Swift.String
            package let diagnostics: Swift.String
        }
    }
#endif
