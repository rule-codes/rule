#if Command
    package import JSON
    package import Rule

    extension Rule.Readme {
        package static let fork: Swift.String =
            "a fork keeps a README of its own, which the judgement text rule-codes-forks describes (F5, F11, F15, F18)"

        package static func fork(_ repository: Rule.Repository.Slug) -> JSON {
            let none = ["README-GENERATED", "README-INTERFACE-STALE", "README-NOTICE", "README-LEFT-OUT", "README-HANDWRITTEN"]
            return .object([("package", .string(repository.description)), ("state", .string("empty")), ("ground", .string(fork))] + none.map { ($0, .number(0)) })
        }
    }
#endif
