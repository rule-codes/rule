internal import Rule

extension Rule.Readme {
    package struct Product: Sendable, Hashable {
        package let name: Swift.String
        package let kind: Swift.String

        package init(name: Swift.String, kind: Swift.String) {
            self.name = name
            self.kind = kind
        }
    }
}
