#if Command
    import Product_Macro
    package import Rule

    extension Rule.Source.Preparation {
        @Memberwise
        package struct Installation: Sendable {
            package let executable: Swift.String
            package let tool: Tool
        }
    }
#endif
