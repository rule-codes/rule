public import Rule_Model

extension Rule.Counted {
    /// A public declaration the generator wrote no counted call for, and why.
    public struct Refusal: Swift.Error, Sendable, Hashable {
        /// The declaration, as `Owner.name(label:)`.
        public let declaration: Swift.String
        /// A fixed text, so reasons can be tallied.
        public let reason: Swift.String
        /// What the reason is about in this case, such as the other declaration a call is the same as.
        public let detail: Swift.String?

        public init(declaration: Swift.String, reason: Swift.String, detail: Swift.String? = nil) {
            self.declaration = declaration
            self.reason = reason
            self.detail = detail
        }
    }
}
