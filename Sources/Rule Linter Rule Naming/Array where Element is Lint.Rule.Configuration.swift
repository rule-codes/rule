public import Lint

extension Array where Element == Lint.Rule.Configuration {
    /// Every rule of these but `forwarder`, skipping deprecated declarations.
    public var `skipping deprecated`: Self {
        map { configuration in
            guard configuration.rule.id != "forwarder" else { return configuration }
            return Lint.Rule.Configuration(
                rule: configuration.rule.`skipping deprecated`,
                mode: configuration.mode,
                severity: configuration.severity
            )
        }
    }
}
