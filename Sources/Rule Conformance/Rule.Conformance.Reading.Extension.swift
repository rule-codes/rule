public import Rule

extension Rule.Conformance.Reading {
    public struct Extension: Sendable, Hashable {
        public let type: Swift.String
        public let protocols: Swift.Set<Swift.String>
        public let sendableWritten: Swift.Bool

        public init(type: Swift.String, protocols: Swift.Set<Swift.String>, sendableWritten: Swift.Bool) {
            self.type = type
            self.protocols = protocols
            self.sendableWritten = sendableWritten
        }
    }
}
