internal import Rule

extension Rule.Readme.Laws {
    package struct Function: Sendable, Hashable {
        package let name: Swift.String
        package let types: Swift.Set<Swift.String>

        package init(name: Swift.String, types: Swift.Set<Swift.String>) {
            self.name = name
            self.types = types
        }
    }
}
