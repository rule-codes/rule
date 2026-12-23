#if Command
    package import Git
    package import Rule
    package import Source_Profile

    extension Rule.Source.Policy {
        package struct Control: Hashable, Sendable {
            package let repository: Rule::Rule.Repository.Slug
            package let path: Git.Path
            package let rule: Rule.Source.Check.ID
            package let findings: Swift.Int

            package init(
                repository: Rule::Rule.Repository.Slug,
                path: Git.Path,
                rule: Rule.Source.Check.ID,
                findings: Swift.Int = 1
            ) {
                precondition(findings > 0, "a negative control must expect at least one finding")
                self.repository = repository
                self.path = path
                self.rule = rule
                self.findings = findings
            }
        }

        package func controls(
            negativeFor repository: Rule::Rule.Repository.Slug
        ) -> [Git.Path: Control] {
            var controls: [Git.Path: Control] = [:]
            for control in negativeControls where control.repository == repository {
                controls[control.path] = control
            }
            return controls
        }
    }

    extension Rule.Source.Policy.Control {

        package var identity: Swift.String { "\(repository):\(path)" }
    }
#endif
