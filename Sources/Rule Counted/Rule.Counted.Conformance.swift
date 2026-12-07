public import Rule_Model

extension Rule.Counted {
    /// A type the package says conforms to protocols: in its declaration or in an extension, with what the
    /// extension requires of the type's generic parameters (`extension Optional: P where Wrapped == Bool`).
    public struct Conformance: Sendable, Hashable {
        /// The type as written, without `Swift.` or a module selector.
        public let type: Swift.String
        /// The protocols as written.
        public let protocols: [Swift.String]
        public let requirements: [Requirement]
        /// Where the conformance is written, as a dotted path, so a protocol named alone is looked up from there
        /// outward; nil at the top level.
        public let scope: Swift.String?

        public init(type: Swift.String, protocols: [Swift.String], requirements: [Requirement] = [], scope: Swift.String? = nil) {
            self.type = type
            self.protocols = protocols
            self.requirements = requirements
            self.scope = scope
        }
    }
}
