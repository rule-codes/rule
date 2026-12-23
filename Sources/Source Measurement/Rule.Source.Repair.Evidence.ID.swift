#if Command
    import Product_Macro

    extension Rule.Source.Repair.Evidence {
        @Memberwise
        package struct ID: Hashable, Sendable {
            package let file: Swift.String
            package let rule: Rule::Rule.Source.Check.ID
        }
    }

    extension Rule.Source.Repair.Evidence {
        package var id: ID { .init(file: file, rule: rule) }
    }
#endif
