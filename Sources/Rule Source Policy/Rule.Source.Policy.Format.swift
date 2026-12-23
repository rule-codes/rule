#if Command
    import Product_Macro
    package import Rule

    extension Rule.Source.Policy {
        @Memberwise
        package struct Format: Sendable {
            package let document: Document
            package let repair: Document
        }
    }
#endif
