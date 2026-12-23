#if Command
    internal import Rule

    extension Rule.Fork.Oracle {
        package struct Subject: Swift.Sendable, Swift.Hashable {
            package var repository: Swift.String
            package var revision: Swift.String
            package var upstream: Swift.String
            package var matches: Swift.String
            package var tag: Swift.String

            package init(
                repository: Swift.String,
                revision: Swift.String,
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
