extension Rule.Source.Repair.Proposal {
    package struct Edit: Hashable, Sendable {
        package let path: Swift.String
        package let expected: Swift.String
        package let replacement: [UInt8]

        package init(path: Swift.String, expected: Swift.String, replacement: [UInt8]) {
            self.path = path
            self.expected = expected
            self.replacement = replacement
        }
    }
}
