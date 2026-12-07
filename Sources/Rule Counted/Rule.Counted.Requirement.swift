public import Rule_Model

extension Rule.Counted {
    /// One requirement on a generic parameter or on one of its associated types, as the source writes it: `T: P & Q`
    /// gives the protocols, `T.Element == UInt8` gives the type it is the same as.
    public struct Requirement: Sendable, Hashable {
        /// What the requirement is on: `T`, `T.Element`, `Element` or `Self.Element`.
        public let subject: Swift.String
        /// The protocols it must conform to, without `Swift.` and without suppressions such as `~Copyable`.
        public let protocols: [Swift.String]
        /// The type it must be the same as.
        public let same: Swift.String?

        public init(subject: Swift.String, protocols: [Swift.String] = [], same: Swift.String? = nil) {
            self.subject = subject
            self.protocols = protocols
            self.same = same
        }
    }
}
