public import Rule

extension Rule.Conformance {
    public struct Addition: Sendable, Hashable {
        public let subject: Subject
        public let conformance: Name
        public let parameters: [Swift.String]

        public init(subject: Subject, conformance: Name, parameters: [Swift.String]) {
            self.subject = subject
            self.conformance = conformance
            self.parameters = parameters
        }
    }
}

extension Rule.Conformance.Addition {
    public var line: Swift.String {
        let name = "Swift.\(conformance.spelled)"
        let clause = parameters.isEmpty ? "" : " where " + parameters.map { "\($0): \(name)" }.joined(separator: ", ")
        return "extension \(subject.name): \(name)\(clause) {}"
    }

    public static func appended(_ additions: [Self], to text: Swift.String) -> (text: Swift.String, lines: [Swift.Int: Self]) {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(Swift.String.init)
        if lines.last?.isEmpty == true { lines.removeLast() }
        var placed: [Swift.Int: Self] = [:]
        lines.append("")
        for addition in additions {
            if let condition = addition.subject.condition { lines.append("#if \(condition)") }
            lines.append(addition.line)
            placed[lines.count] = addition
            if addition.subject.condition != nil { lines.append("#endif") }
        }
        return (lines.joined(separator: "\n") + "\n", placed)
    }
}
