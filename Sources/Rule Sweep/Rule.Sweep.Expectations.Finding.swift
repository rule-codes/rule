import Git
package import JSON
import Product_Macro
package import Rule

extension Rule.Sweep.Expectations {
    @Memberwise
    package struct Finding: Sendable, Hashable {
        package let commit: Swift.String
        package let file: Swift.String
        package let line: Swift.Int
        package let kind: Kind
        package let test: Swift.String
        package let named: Swift.Bool
    }
}

extension Rule.Sweep.Expectations.Finding {
    init(_ loss: Rule.Sweep.Expectations.Loss, of commit: Git.Commit) {
        let message = commit.message.lowercased()
        self.init(
            commit: commit.id.description,
            file: loss.file,
            line: loss.line,
            kind: loss.kind,
            test: loss.test,
            named: Rule.Sweep.Expectations.Name.candidates(file: loss.file, test: loss.test).contains { message.contains($0.lowercased()) }
        )
    }

    package var json: JSON {
        .object([
            ("commit", .string(commit)), ("file", .string(file)), ("line", .number(line)),
            ("kind", .string(kind.rawValue)), ("test", .string(test)), ("named", .bool(named)),
        ])
    }
}
