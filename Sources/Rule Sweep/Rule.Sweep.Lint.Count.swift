internal import JSON
public import Rule

extension Rule.Sweep.Lint {
    public struct Count: Swift.Sendable, Swift.Hashable {
        public var tool: Swift.String
        public var rule: Swift.String
        public var severity: Swift.String
        public var findings: Swift.Int

        public init(tool: Swift.String, rule: Swift.String, severity: Swift.String, findings: Swift.Int) {
            self.tool = tool
            self.rule = rule
            self.severity = severity
            self.findings = findings
        }
    }
}

extension Rule.Sweep.Lint.Count {

    public static func == (lhs: Self, rhs: Self) -> Swift.Bool {
        lhs.tool == rhs.tool && lhs.rule == rhs.rule && lhs.severity == rhs.severity
    }

    public func hash(into hasher: inout Swift.Hasher) {
        hasher.combine(tool)
        hasher.combine(rule)
        hasher.combine(severity)
    }
}
