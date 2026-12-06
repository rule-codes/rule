public import Rule_Model

extension Rule.Counted {
    /// A public declaration the generator wrote no counted call for, and why.
    public struct Refusal: Swift.Error, Sendable, Hashable {
        /// The declaration, as `Owner.name(label:)`.
        public let declaration: Swift.String
        public let reason: Swift.String

        public init(declaration: Swift.String, reason: Swift.String) {
            self.declaration = declaration
            self.reason = reason
        }
    }
}
