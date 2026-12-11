public import Rule

extension Rule.Composition.Case {
    public struct Test: Swift.Sendable, Swift.Equatable {
        public var name: Swift.String
        public var isAsync: Swift.Bool
        public var conditions: [Swift.String]

        public init(name: Swift.String, isAsync: Swift.Bool = false, conditions: [Swift.String] = []) {
            self.name = name
            self.isAsync = isAsync
            self.conditions = conditions
        }
    }
}
