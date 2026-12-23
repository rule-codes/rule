#if Command
    public import Git
    public import Rule

    extension Rule.Repository.Policy {
        public enum Index {}
    }

    extension Rule.Repository.Policy.Index {
        public static func findings(
            in tracked: [Git.Path],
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
            let names = Rule.Repository.Policy.Name.messages(in: tracked).map { message in
                Finding(code: "FILE-NAME-001", message: message, refuses: true)
            }
            return tooling + prose + kinds + names
        }
    }
#endif
