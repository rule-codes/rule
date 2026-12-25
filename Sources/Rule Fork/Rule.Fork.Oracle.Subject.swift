#if Command
    package import Git
    package import Rule

    extension Rule.Fork.Oracle {
        package struct Subject: Swift.Sendable, Swift.Hashable {
            package var repository: Rule::Rule.Repository.Slug
            package var revision: Git::Git.Object.ID
            package var upstream: Swift.String
            package var matches: Swift.String
            package var tag: Swift.String

            package init(
                repository: Rule::Rule.Repository.Slug,
                revision: Git::Git.Object.ID,
                upstream: Swift.String,
                matches: Swift.String,
                tag: Swift.String? = nil
            ) {
                self.repository = repository
                self.revision = revision
                self.upstream = upstream
                self.matches = matches
                self.tag = tag ?? matches
            }
        }
    }
#endif
