package import Rule
extension Rule.Usage {
    package struct Use: Sendable, Hashable {
        package let name: Name
        package let dependents: [Swift.String]

        package init(name: Name, dependents: [Swift.String]) {
            self.name = name
            self.dependents = dependents
        }
    }
}

extension Rule.Usage.Use {
    package var unused: Swift.Bool { dependents.isEmpty }
}
