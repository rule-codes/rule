#if Command
    import Rule

    extension Rule.Application.Sweep.Heads {
        package struct Entry: Sendable, Equatable {
            package let name: Swift.String
            package let owner: Swift.String
            package let sha: Swift.String
            package let description: Swift.String

            package init(name: Swift.String, owner: Swift.String, sha: Swift.String, description: Swift.String = "") {
                self.name = name
                self.owner = owner
                self.sha = sha
                self.description = description
            }
        }
    }
#endif
