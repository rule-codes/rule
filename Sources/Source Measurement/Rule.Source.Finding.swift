extension Rule.Source {
    public struct Finding: Hashable, Sendable {
        public let rule: Rule.Source.Check.ID
        public let diagnostic: Diagnostic.Record
        public let repair: Repair.Capability

        public init(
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
    /// This finding at warning severity; every other field is unchanged.
    public var demoted: Self {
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
