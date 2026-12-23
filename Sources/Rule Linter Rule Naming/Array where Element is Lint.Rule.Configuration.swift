#if Command
    public import Lint
    public import Lint_Place

    extension Array where Element == Lint.Rule.Configuration {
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
#endif
