internal import Rule

extension Rule.Conformance.Reading {
    package struct Extension: Sendable, Hashable {
        package let type: Swift.String
        package let protocols: Swift.Set<Swift.String>
        package let sendableWritten: Swift.Bool

        package init(type: Swift.String, protocols: Swift.Set<Swift.String>, sendableWritten: Swift.Bool) {
            self.type = type
            self.protocols = protocols
            self.sendableWritten = sendableWritten
        }
    }
}
