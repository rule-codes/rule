internal import Rule

extension Rule.Fork {
    package struct Tag: Swift.Sendable, Swift.Hashable {
        package var name: Swift.String
        package var commit: Swift.String

        package init(name: Swift.String, commit: Swift.String) {
            self.name = name
            self.commit = commit
        }
    }
}
