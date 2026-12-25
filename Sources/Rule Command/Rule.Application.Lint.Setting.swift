#if Command
    import Environment
    import File_System
    import Git
    import Git_Client
    import Rule
    import Rule_Source
    import Rule_Source_Policy
    import Rule_Source_Workspace
    import Source_Measurement

    extension Rule.Application.Lint {
        struct Setting: Sendable {
            let root: File.Path
            let repository: Rule::Rule.Repository.Slug
            let identity: Swift.String
            let standing: Rule::Rule.Repository.Standing
            let bundle: Rule::Rule.Source.Bundle
            let application: Rule::Rule.Source.Application
            let linter: Rule::Rule.Source.Application.Executable
            let tools: File.Directory?
            let notes: [Swift.String]
            private let git: Git.Client
        }
    }

    extension Rule.Application.Lint.Setting {
        init(
            at root: File.Path,
            origin: Rule::Rule.Repository.Slug,
            revision: Swift.String,
            inventory: Rule::Rule.Inventory,
            roles: Rule::Rule.Roles,
            stated: Swift.String = "",
            git: Git.Client
        ) throws(Rule::Rule.Error) {
            let (repository, moved) = try Rule::Rule.Repository.present(origin, in: inventory)
            let (inventoried, line) = Rule.Application.Lint.standing(
                of: "\(repository)",
                in: inventory,
                roles: roles,
                stated: stated
            )
            let (standing, upstream) = Rule.Application.Fork.standing(inventoried, of: inventory["\(repository)"], at: "\(root)")
            self.root = root
            self.repository = repository
            self.identity = "\(repository)@\(revision)"
            self.standing = standing
            self.bundle = try Rule::Rule.Source.Application.bundle(Rule::Rule.Repository.Coordinate.bundle(kind: standing.kind))
            self.application = Rule::Rule.Source.Application(standing: standing)
            self.linter = try Rule::Rule.Source.Application.Executable.running()
            self.tools = Rule::Rule.Source.Application.tools(
                cache: Environment.read("XDG_CACHE_HOME"),
                home: Environment.read("HOME")
            )
            self.notes = [moved, line, upstream].compactMap { $0 }
            self.git = git
        }

        func prepared() async throws(Rule::Rule.Error) -> (
            subject: Rule::Rule.Source.Subject,
            preparation: Rule::Rule.Source.Preparation
        ) {
            let subject = try Rule::Rule.Source.Workspace.subject(identity: identity, root: "\(root)", using: git)
            return (subject, try await application.prepare(subject: subject, tools: tools, linter: linter))
        }

        func rules(for kinds: [Rule::Rule.Source.Kind], brief: Swift.Bool = false) async throws(Rule::Rule.Error) -> Swift.String {
            let (subject, preparation) = try await prepared()
            return try await application.rules(
                subject: subject,
                bundle: bundle,
                kinds: kinds,
                brief: brief,
                preparation: preparation
            )
        }
    }
#endif
