internal import Rule

extension Rule.Index.Unit {
    package struct Source: Hashable, Sendable {
        package let file: Swift.String
        package let record: Swift.String

        package init(file: Swift.String, record: Swift.String) {
            self.file = file
            self.record = record
        }
    }
}
