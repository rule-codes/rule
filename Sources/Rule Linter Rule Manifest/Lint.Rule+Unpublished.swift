internal import Lint

extension Lint.Rule {
    /// This rule for a repository that is not public: such a repository grants no licence, so it holds no licence
    /// file and the rule reads nothing there (rule-codes/rule#47). Its id, severity, suppression and repair are its
    /// own; its one control is the private repository with no licence file.
    internal func unpublished(control: Lint.Rule.Control.ID) -> Lint.Rule {
        Lint.Rule(
            id: id,
            default: severity.default,
            suppression: suppression,
            controls: [
                .init(
                    id: control,
                    source: "let package = Package(name: \"Fixture\")",
                    path: "Package.swift",
                    expectation: .clean,
                    applicability: .inapplicable,
                    license: .absent
                )
            ],
            observe: { _, _ in
                Lint.Rule.Observation(findings: [], coverage: .measured, applicability: .inapplicable)
            },
            repair: repair
        )
    }
}
