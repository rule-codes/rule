#if Command
    import Product_Macro

    extension Rule.Source.Repair.Transaction {
        @Memberwise
        package struct Member: Sendable {
            package let plan: Rule::Rule.Source.Repair.Plan
            package let subject: Rule::Rule.Source.Subject.Binding
            package let profile: Rule::Rule.Source.Profile.Digest
            package let sources: Rule::Rule.Source.Files.Digest
            package let files: Rule::Rule.Source.Repair.Disk
        }
    }
#endif
