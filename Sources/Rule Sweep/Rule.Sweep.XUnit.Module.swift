public import Rule

extension Rule.Sweep.XUnit {
    public struct Module: Swift.Sendable, Swift.Equatable {
        public var tests: Swift.Int
        public var failed: Swift.Int
        public var longest: Swift.Int

        public init(tests: Swift.Int = 0, failed: Swift.Int = 0, longest: Swift.Int = 0) {
            self.tests = tests
            self.failed = failed
            self.longest = longest
        }
    }
}
