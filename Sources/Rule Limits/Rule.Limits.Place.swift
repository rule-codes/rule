internal import Rule

extension Rule.Limits {
    package struct Place: Hashable, Sendable {
        package let source: Swift.String
        package let line: Swift.Int

        package init(source: Swift.String, line: Swift.Int) {
            self.source = source
            self.line = line
        }
    }
}

extension Rule.Limits.Place: CustomStringConvertible {
    package var description: Swift.String { "\(source):\(line)" }
}
