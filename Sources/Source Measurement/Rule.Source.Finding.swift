#if Command
    import Product_Macro

    extension Rule.Source {
        @Memberwise
        package struct Finding: Hashable, Sendable {
            package let rule: Rule.Source.Check.ID
            package let diagnostic: Diagnostic.Record
            package let repair: Repair.Capability
        }
    }

    extension Rule.Source.Finding {
        package var demoted: Self {
            .init(
                rule: rule,
                diagnostic: .init(
                    location: diagnostic.location,
                    severity: .warning,
                    identifier: diagnostic.identifier,
                    message: diagnostic.message
                ),
                repair: repair
            )
        }
    }
#endif
