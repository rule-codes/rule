internal import JSON
public import Rule

extension Rule.Composition.Plan {
    public struct Part: Swift.Sendable, Swift.Equatable {
        public var id: Swift.String
        public var tested: [Swift.String]
        public var members: [Swift.String]
        public var files: Swift.Int

        public init(id: Swift.String, tested: [Swift.String], members: [Swift.String], files: Swift.Int) {
            self.id = id
            self.tested = tested
            self.members = members
            self.files = files
        }
    }
}
