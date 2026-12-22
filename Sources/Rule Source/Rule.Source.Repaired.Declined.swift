internal import Rule

extension Rule.Source.Repaired {
    package struct Declined: Sendable, Equatable {
        package let file: Swift.String
        package let reason: Swift.String

        package init(file: Swift.String, reason: Swift.String) {
            self.file = file
            self.reason = reason
        }
    }
}
