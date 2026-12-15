public import Rule

extension Rule.Repository.Policy {
    public enum Index {}
}

extension Rule.Repository.Policy.Index {
    // swift-linter:disable:next raw concept
    // REASON: tracked entries as the git index lists them; git admits names with control characters, which File.Path refuses, and such a file must still be reported.
    public static func findings(
        in tracked: [Swift.String],
        repository: Rule::Rule.Repository.Slug,
        class: Swift.String
    ) -> [Finding] {
        let tooling = Rule.Repository.Policy.Tooling.findings(in: tracked).map { path in
            Finding(code: "TOOL-STATE-001", message: Rule.Repository.Policy.Tooling.message(path), refuses: true)
        }
        let prose = Rule.Repository.Policy.Prose.findings(in: tracked, repository: repository).map { path in
            Finding(code: "PROSE-001", message: Rule.Repository.Policy.Prose.message(path), refuses: false)
        }
        let kinds = Rule.Repository.Policy.Tracked.findings(in: tracked, class: `class`).map { path in
            Finding(code: "FILE-KIND-001", message: Rule.Repository.Policy.Tracked.message(path, class: `class`), refuses: true)
        }
        return tooling + prose + kinds
    }
}
