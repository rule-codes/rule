public import GitHub
public import Rule
public import Source_Profile

extension Rule.Source.Policy {
    public struct Control: Hashable, Sendable {
        public let repository: GitHub::GitHub.Repository.Slug
        // swift-linter:disable:next raw concept
        // REASON: a path inside the repository as Git lists it, with / on every platform, compared whole and written to the report's JSON; looked at Path and File.Path, which Win32 spells with \ and which add a parse that can fail.
        public let path: Swift.String
        public let rule: Rule.Source.Check.ID
        public let findings: Swift.Int

        public init(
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

    public func controls(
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

    public var identity: Swift.String { "\(repository):\(path)" }
}
