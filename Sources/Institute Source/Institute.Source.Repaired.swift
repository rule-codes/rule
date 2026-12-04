public import Institute_Model

extension Institute.Source {
    /// What one repair of a package did.
    public struct Repaired: Sendable, Equatable {
        /// The files rewritten, relative to the package root, sorted.
        public let rewritten: [Swift.String]
        /// The files a repair made, sorted.
        public let created: [Swift.String]
        /// The files a repair removed, their text now in another file, sorted.
        public let deleted: [Swift.String]
        /// The files a repair renamed, sorted by the old name.
        public let moved: [Moved]
        /// The files with repairable findings that were left as they were,
        /// each with the reason, sorted by file.
        public let declined: [Declined]

        public init(
            rewritten: [Swift.String],
            created: [Swift.String] = [],
            deleted: [Swift.String] = [],
            moved: [Moved] = [],
            declined: [Declined]
        ) {
            self.rewritten = rewritten.sorted()
            self.created = created.sorted()
            self.deleted = deleted.sorted()
            self.moved = moved.sorted { ($0.from, $0.to) < ($1.from, $1.to) }
            self.declined = declined.sorted { ($0.file, $0.reason) < ($1.file, $1.reason) }
        }
    }
}

extension Institute.Source.Repaired {
    /// Whether the repair changed a file of the package.
    public var changed: Swift.Bool {
        !(rewritten.isEmpty && created.isEmpty && deleted.isEmpty && moved.isEmpty)
    }
}
