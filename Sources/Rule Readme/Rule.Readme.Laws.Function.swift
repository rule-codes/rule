internal import Rule

extension Rule.Readme.Laws {
    package struct Function: Sendable, Hashable {
        package let name: Swift.String

        package init(name: Swift.String) {
            self.name = name
        }
    }
}
