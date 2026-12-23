#if Command
    import Git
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

    extension Rule.Application.Sweep.Head {
        func commit(of name: Swift.String) throws(Rule::Rule.Error) -> Git.Object.ID {
            guard let commit = Git.Object.ID(rawValue: sha) else { throw .configuration("heads.json gives no commit of \(name)") }
            return commit
        }
    }
#endif
