package import Rule

extension Rule.Conformance {
    package struct Question: Sendable, Hashable {
        package let subject: Subject
        package let conformance: Name
        package let type: Swift.String

        package init(subject: Subject, conformance: Name, type: Swift.String) {
            self.subject = subject
            self.conformance = conformance
            self.type = type
        }
    }
}
