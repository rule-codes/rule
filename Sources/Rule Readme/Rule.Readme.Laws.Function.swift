public import Rule

extension Rule.Readme.Laws {
    public struct Function: Sendable, Hashable {
        public let name: Swift.String
        public let types: Swift.Set<Swift.String>

        public init(name: Swift.String, types: Swift.Set<Swift.String>) {
            self.name = name
            self.types = types
        }
    }
}
