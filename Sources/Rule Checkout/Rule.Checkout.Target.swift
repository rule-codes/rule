public import Rule

extension Rule.Checkout {
    public struct Target: Swift.Sendable, Swift.Hashable {
        public let name: Swift.String
        public let own: [Swift.String]
        public let reach: [Swift.String]
        public let tested: Swift.String?

        public init(
            name: Swift.String,
            own: some Swift.Sequence<Swift.String> = [],
            reach: some Swift.Sequence<Swift.String> = [],
            tested: Swift.String? = nil
        ) {
            self.name = name
            self.own = Swift.Set(own).sorted()
            self.reach = Swift.Set(reach).sorted()
            self.tested = tested
        }
    }
}
