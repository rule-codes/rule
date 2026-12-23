#if Command
    import Product_Macro

    extension Rule.Source.Measurement {
        @Memberwise
        package struct Rules: Sendable {
            package let active: [Rule.Source.Check.ID]
            package let applicable: [Rule.Source.Check.ID]
        }
    }
#endif
