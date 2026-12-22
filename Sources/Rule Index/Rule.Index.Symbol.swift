package import Rule

extension Rule.Index {
    package struct Symbol: Hashable, Sendable {
        package let kind: Kind
        package let name: Swift.String
        package let identifier: Swift.String

        package init(kind: Kind, name: Swift.String, identifier: Swift.String) {
            self.kind = kind
            self.name = name
            self.identifier = identifier
        }
    }
}
