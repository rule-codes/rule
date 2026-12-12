public import Rule

extension Rule.Counted {
    public struct Requirement: Sendable, Hashable {
        public let subject: Swift.String
        public let protocols: [Swift.String]
        public let same: Swift.String?

        public init(subject: Swift.String, protocols: [Swift.String] = [], same: Swift.String? = nil) {
            self.subject = subject
            self.protocols = protocols
            self.same = same
        }
    }
}
