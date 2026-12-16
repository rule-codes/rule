extension Manifest.Traits {
    package struct Change: Sendable, Equatable {
        package let identity: Swift::String
        package let added: [Swift::String]
        package let removed: [Swift::String]

        package init(identity: Swift::String, added: [Swift::String], removed: [Swift::String]) {
            self.identity = identity
            self.added = added
            self.removed = removed
        }
    }
}
