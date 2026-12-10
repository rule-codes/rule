public import Rule

extension Rule.Conformance {
    public struct Question: Sendable, Hashable {
        public let subject: Subject
        public let conformance: Name
        public let type: Swift.String

        public init(subject: Subject, conformance: Name, type: Swift.String) {
            self.subject = subject
            self.conformance = conformance
            self.type = type
        }
    }
}
