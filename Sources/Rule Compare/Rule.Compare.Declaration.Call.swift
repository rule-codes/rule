import Rule

extension Rule.Compare.Declaration {
    package struct Call: Sendable, Hashable {
        package let name: Swift.String
        package let labels: [Swift.String]

        package init(name: Swift.String, labels: [Swift.String]) {
            self.name = name
            self.labels = labels
        }
    }
}
