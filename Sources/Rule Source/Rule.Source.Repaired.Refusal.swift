public import Rule

extension Rule.Source.Repaired {
    public struct Refusal: Swift.Error, Sendable, Equatable, CustomStringConvertible {
        public let description: Swift.String

        public init(_ description: Swift.String) {
            self.description = description
        }
    }
}
