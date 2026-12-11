public import Rule

extension Rule.Composition {
    public struct Case: Swift.Sendable, Swift.Equatable {
        public var name: Swift.String
        public var conditions: [Swift.String]
        public var tests: [Test]

        public init(name: Swift.String, conditions: [Swift.String] = [], tests: [Test]) {
            self.name = name
            self.conditions = conditions
            self.tests = tests
        }
    }
}
