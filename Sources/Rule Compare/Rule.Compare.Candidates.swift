#if Command
    package import Git
    package import Rule

    extension Rule.Compare {
        package struct Candidates: Sendable {
            package let declaration: Declaration
            package let file: Git.Path
            package let found: [Candidate]
            package var using: Swift.Set<Rule.Repository.Slug>

            package init(
                declaration: Declaration,
                file: Git.Path = "source.swift",
                found: [Candidate],
                using: Swift.Set<Rule.Repository.Slug> = []
            ) {
                self.declaration = declaration
                self.file = file
                self.found = found
                self.using = using
            }
        }
    }

    extension Rule.Compare.Candidates {
        package static var each: Swift.Int { 3 }
        package static var push: Swift.Int { 10 }
        package static var words: Swift.Int { 2 }

        package func rank(_ candidate: Rule.Compare.Candidate) -> Swift.Int {
            if using.contains(candidate.repository) { return 0 }
            let result = Rule.Compare.Candidate.bare(declaration.result)
            return !result.isEmpty && candidate.result == result ? 1 : 2
        }

        package var ordered: [Rule.Compare.Candidate] {
            let words = declaration.words
            guard words.count >= Self.words else { return [] }
            var seen: Swift.Set<Swift.String> = []
            return Swift.Array(
                found
                    .filter { $0.isCallable && $0.isShipped && $0.names(words) && !$0.isCalled(by: declaration) }
                    .filter { seen.insert("\($0.repository) \($0.name)").inserted }
                    .sorted { first, second in
                        let ranks = (rank(first), rank(second))
                        if ranks.0 != ranks.1 { return ranks.0 < ranks.1 }
                        if first.depth != second.depth { return first.depth < second.depth }
                        if first.repository != second.repository { return first.repository.description < second.repository.description }
                        return first.name < second.name
                    }
                    .prefix(Self.each)
            )
        }
    }
#endif
