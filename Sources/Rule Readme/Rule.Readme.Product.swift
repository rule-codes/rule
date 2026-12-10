public import Rule

extension Rule.Readme {
    public struct Product: Sendable, Hashable {
        public let name: Swift.String
        public let kind: Swift.String

        public init(name: Swift.String, kind: Swift.String) {
            self.name = name
            self.kind = kind
        }
    }
}
