public import Rule

extension Rule.Fork {
    public struct Tag: Swift.Sendable, Swift.Hashable {
        public var name: Swift.String
        public var commit: Swift.String

        public init(name: Swift.String, commit: Swift.String) {
            self.name = name
            self.commit = commit
        }
    }
}
