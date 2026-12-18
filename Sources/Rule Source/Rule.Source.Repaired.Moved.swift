internal import Rule

extension Rule.Source.Repaired {
    package struct Moved: Sendable, Equatable {
        package let from: Swift.String
        package let to: Swift.String

        package init(from: Swift.String, to: Swift.String) {
            self.from = from
            self.to = to
        }
    }
}
