public import Rule

extension Rule.Readme.Contract {
    public struct Operation: Sendable, Hashable {
        public let name: Swift.String
        public let method: Swift.String?
        public let path: Swift.String?

        public init(name: Swift.String, method: Swift.String? = nil, path: Swift.String? = nil) {
            self.name = name
            self.method = method
            self.path = path
        }
    }
}
