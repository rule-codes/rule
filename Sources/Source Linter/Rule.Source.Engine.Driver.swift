extension Rule.Source.Engine.Driver {
    /// - Parameter generated: the paths, as a subject lists them, of its
    ///   files that say they are generated; swift-linter does not read them.
    public static func linter(
        process: Rule_Model::Rule.Source.Engine.Process,
        generated: @escaping @Sendable (Rule_Model::Rule.Source.Subject) -> Swift.Set<Swift.String>
    ) -> Self {
        let id = Rule_Model::Rule.Source.Engine.ID("swift-linter")
        return Self(
            id: id,
            measure: { subject, profile in
                let result = await process.run(
                    profile.executable,
                    ["--profile", profile.configurationPath, subject.root],
                    subject.root,
                    profile.environment.merging(
                        [
                            "SWIFT_LINTER_FORMAT": "structured",
                            "SWIFT_LINTER_EXIT_POLICY": "strict",
                        ],
                        uniquingKeysWith: { _, required in required }
                    )
                )
                return Rule_Model::Rule.Source.Measurement.linter(
                    engine: id,
                    subject: subject,
                    rules: profile.rules,
                    generated: generated(subject),
                    status: result.status,
                    output: result.output,
                    diagnostics: result.diagnostics
                )
            },
            repair: { _, _ in
                .init(
                    edits: [],
                    refusals: [.init(code: "unsupported", detail: "linter proposal unavailable")]
                )
            }
        )
    }
}
