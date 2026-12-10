public import Rule
extension Rule.Usage {
    public struct Use: Sendable, Hashable {
        public let name: Name
        public let dependents: [Swift.String]

        public init(name: Name, dependents: [Swift.String]) {
            self.name = name
            self.dependents = dependents
        }
    }
}

extension Rule.Usage.Use {
    public var unused: Swift.Bool { dependents.isEmpty }
}
