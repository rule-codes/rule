#if Command
    import Command
    import Console
    import JSON
    import Process
    import Rule
    import Rule_Readme
    import Time

    extension Rule.Application.Answers {

        enum Question: Swift.String, Sendable, CaseIterable {
            case guidance
            case placement
            case roles
            case checks
            case readiness
            case traits
            case interface
        }
    }

    extension Rule.Application.Answers.Question {
        func path(of repository: Swift.String) -> Swift.String {
            switch self {
            case .guidance: "/guidance.json?repository=\(repository)&kind=source"
            case .placement: "/repositories/placement.json"
            case .roles: "/repositories/roles.json"
            case .checks: "/repositories/checks.json"
            case .readiness: "/repositories/ready.json"
            case .traits: "/repositories/traits.json?repository=\(repository)"
            case .interface: "/packages/\(repository)/interface.json"
            }
        }

        func read(_ text: Swift.String, repository: Swift.String) throws(Rule::Rule.Error) {
            switch self {
            case .guidance:
                guard let slug = Rule::Rule.Repository.Slug(repository) else { throw .configuration("\(repository) is no owner/name") }
                _ = try Rule.Application.Context.markdown(text, repository: slug)

            case .placement:
                guard try Rule::Rule.Inventory(Swift.Array(text.utf8))[repository] != nil else { throw .configuration("it does not hold \(repository)") }

            case .roles:
                guard try Rule::Rule.Roles(Swift.Array(text.utf8)) != Rule::Rule.Roles() else { throw .configuration("it holds no role") }

            case .checks:
                guard try !Rule.Application.Tag.Swept(text).built.isEmpty else { throw .configuration("it holds no check of a build") }

            case .readiness:
                guard try !Rule.Application.Tag.Readiness(text).missing.isEmpty else { throw .configuration("it holds no repository") }

            case .traits:
                _ = try Rule.Application.Traits.derivation(text, package: repository)

            case .interface:
                guard try !Rule::Rule.Readme.Interface(json: text).modules.isEmpty else { throw .configuration("it holds no symbol") }
            }
        }
    }
#endif
