public import Rule

extension Rule.Readme.Interface {
    public struct Symbol: Sendable, Hashable {
        public let kind: Swift.String
        public let name: Swift.String

        public init(kind: Swift.String, name: Swift.String) {
            self.kind = kind
            self.name = name
        }
    }
}
