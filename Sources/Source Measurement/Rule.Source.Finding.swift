extension Rule.Source {
    package struct Finding: Hashable, Sendable {
        package let rule: Rule.Source.Check.ID
        package let diagnostic: Diagnostic.Record
        package let repair: Repair.Capability

        package init(
            rule: Rule.Source.Check.ID,
            diagnostic: Diagnostic.Record,
            repair: Repair.Capability
        ) {
            self.rule = rule
            self.diagnostic = diagnostic
            self.repair = repair
        }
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
