#if Command
    import Product_Macro

    extension Manifest.Traits {
        @Memberwise
        package struct Change: Sendable, Equatable {
            package let identity: Swift::String
            package let added: [Swift::String]
            package let removed: [Swift::String]
        }
    }
#endif
