import Rule

extension Rule.Application.Sweep {
    struct Head: Sendable, Equatable {
        let sha: Swift.String
        let owner: Swift.String

        init(sha: Swift.String, owner: Swift.String = Rule.organization) {
            self.sha = sha
            self.owner = owner
        }
    }
}
