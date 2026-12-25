#if Command
    import Cardinal
    package import Git
    package import JSON
    package import Path
    import Product_Macro
    package import Rule
    package import Sweep

    extension Rule.Sweep.Expectations {
        @Memberwise
        package struct Finding: Sendable, Hashable {
            package let commit: Git.Object.ID
            package let file: Path::Path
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
                commit: commit.id,
                file: Path::Path(stringLiteral: loss.file.rawValue),
                line: loss.line,
                kind: loss.kind,
                test: loss.test,
                named: Rule.Sweep.Expectations.Name.candidates(file: loss.file, test: loss.test).contains { message.contains($0.lowercased()) }
            )
        }

        package var json: JSON {
            .object([
                ("commit", .string(commit.description)), ("file", .string(file.string)), ("line", .number(line)),
                ("kind", .string(kind.rawValue)), ("test", .string(test)), ("named", .bool(named)),
            ])
        }

        package func loosening(name: Swift.String, owner: Swift.String) throws(Rule.Error) -> Sweep::Sweep.Loosening {
            guard let path = Git::Git.Path(rawValue: file.string) else {
                throw .configuration("a loosened expectation of \(name) names no commit and file: \(commit) \(file)")
            }
            return .init(
                name: name,
                owner: owner,
                commit: commit,
                file: path,
                line: Cardinal(UInt(clamping: line)),
                kind: kind.rawValue,
                test: test,
                named: named
            )
        }
    }
#endif
