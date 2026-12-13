internal import JSON
package import Rule

extension Rule.Sweep.Lint {
    package struct Count: Swift.Sendable, Swift.Hashable {
        package var tool: Swift.String
        package var rule: Swift.String
        package var severity: Swift.String
        package var findings: Swift.Int

        package init(tool: Swift.String, rule: Swift.String, severity: Swift.String, findings: Swift.Int) {
            self.tool = tool
            self.rule = rule
            self.severity = severity
            self.findings = findings
        }
    }
}

extension Rule.Sweep.Lint.Count {

    package static func == (lhs: Rule.Sweep.Lint.Count, rhs: Rule.Sweep.Lint.Count) -> Swift.Bool {
        lhs.tool == rhs.tool && lhs.rule == rhs.rule && lhs.severity == rhs.severity
    }

    package func hash(into hasher: inout Swift.Hasher) {
        hasher.combine(tool)
        hasher.combine(rule)
        hasher.combine(severity)
    }
}
