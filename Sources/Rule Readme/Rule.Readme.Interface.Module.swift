public import Rule

extension Rule.Readme.Interface {
    public struct Module: Sendable, Hashable {
        public let name: Swift.String
        public let symbols: [Symbol]

        public init(name: Swift.String, symbols: [Symbol]) {
            self.name = name
            self.symbols = symbols
        }
    }
}
