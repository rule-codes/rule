public import Rule

extension Rule.Source {
    public struct Repaired: Sendable, Equatable {
        public let rewritten: [Swift.String]
        public let added: [Swift.String]
        public let deleted: [Swift.String]
        public let moved: [Moved]
        public let declined: [Declined]

        public init(
            rewritten: [Swift.String],
            added: [Swift.String] = [],
            deleted: [Swift.String] = [],
            moved: [Moved] = [],
            declined: [Declined]
        ) {
            self.rewritten = rewritten.sorted()
            self.added = added.sorted()
            self.deleted = deleted.sorted()
            self.moved = moved.sorted { ($0.from, $0.to) < ($1.from, $1.to) }
            self.declined = declined.sorted { ($0.file, $0.reason) < ($1.file, $1.reason) }
        }
    }
}

extension Rule.Source.Repaired {
    public var changed: Swift.Bool {
        !(rewritten.isEmpty && added.isEmpty && deleted.isEmpty && moved.isEmpty)
    }
}
