#if Command
    import Cardinal
    import Git
    package import JSON
    import Product_Macro
    package import Rule
    package import Sweep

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

        package func loosening(name: Swift.String, owner: Swift.String) throws(Rule.Error) -> Sweep::Sweep.Loosening {
            guard let commit = Git.Object.ID(rawValue: commit), let file = Git.Path(rawValue: file) else {
                throw .configuration("a loosened expectation of \(name) names no commit and file: \(commit) \(file)")
            }
            return .init(
                name: name,
                owner: owner,
                commit: commit,
                file: file,
                line: Cardinal(UInt(clamping: line)),
                kind: kind.rawValue,
                test: test,
                named: named
            )
        }
    }
#endif
