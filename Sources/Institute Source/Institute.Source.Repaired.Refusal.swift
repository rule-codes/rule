public import Institute_Model

extension Institute.Source.Repaired {
    /// Why a proposed edit cannot be applied to the package as it is.
    public struct Refusal: Swift.Error, Sendable, Equatable, CustomStringConvertible {
        public let description: Swift.String

        public init(_ description: Swift.String) {
            self.description = description
        }
    }
}
