internal import Rule

extension Rule.Readme.Interface {
    package struct Symbol: Sendable, Hashable {
        package let kind: Swift.String
        package let name: Swift.String

        package init(kind: Swift.String, name: Swift.String) {
            self.kind = kind
            self.name = name
        }
    }
}
