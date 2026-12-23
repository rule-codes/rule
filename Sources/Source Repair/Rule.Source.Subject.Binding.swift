#if Command
    import Product_Macro

    extension Rule.Source.Subject {
        @Memberwise
        package struct Binding: Hashable, Sendable {
            package let identity: Swift.String
            package let digest: NIST.FIPS.`180-4`.Digest
        }
    }

    extension Rule.Source.Subject.Binding: JSON.Coded {

        package static var coder: Coder { Coder() }
    }
#endif
