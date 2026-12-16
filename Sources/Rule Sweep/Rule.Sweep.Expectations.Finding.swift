package import JSON
package import Rule

extension Rule.Sweep.Expectations {
    package struct Finding: Sendable, Hashable {
        package let commit: Swift.String
        package let file: Swift.String
        package let line: Swift.Int
        package let kind: Kind
        package let test: Swift.String
        package let named: Swift.Bool

        package init(commit: Swift.String, file: Swift.String, line: Swift.Int, kind: Kind, test: Swift.String, named: Swift.Bool) {
            self.commit = commit
            self.file = file
            self.line = line
            self.kind = kind
            self.test = test
            self.named = named
        }
    }
}

extension Rule.Sweep.Expectations.Finding {
    package var json: JSON {
        .object([
            ("commit", .string(commit)), ("file", .string(file)), ("line", .number(line)),
            ("kind", .string(kind.rawValue)), ("test", .string(test)), ("named", .bool(named)),
        ])
    }
}
