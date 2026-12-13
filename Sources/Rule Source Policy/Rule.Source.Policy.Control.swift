package import GitHub
package import Rule
package import Source_Profile

extension Rule.Source.Policy {
    package struct Control: Hashable, Sendable {
        package let repository: GitHub::GitHub.Repository.Slug
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, compared whole and written to the report's JSON; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        package let path: Swift.String
        package let rule: Rule.Source.Check.ID
        package let findings: Swift.Int

        package init(
            repository: GitHub::GitHub.Repository.Slug,
            // swift-linter:disable:next raw concept
            // REASON: a path inside the repository as Git lists it, with / on every platform, compared whole and written to the report's JSON; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
            path: Swift.String,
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
        negativeFor repository: GitHub::GitHub.Repository.Slug
    ) -> [Swift.String: Control] {
        var controls: [Swift.String: Control] = [:]
        for control in negativeControls where control.repository == repository {
            controls[control.path] = control
        }
        return controls
    }
}

extension Rule.Source.Policy.Control {

    package var identity: Swift.String { "\(repository):\(path)" }
}
