#if Command
    import JSON
    import Product_Macro
    import Rule
    import Version

    extension Rule.Application.Tag {
        @Memberwise
        struct Pin: Swift.Sendable, Swift.Equatable {
            var name: Swift.String
            var sha: Swift.String
            var role: Role = .row
            var version: Version.Semantic?
            var earlier: Version.Semantic?
        }
    }

    extension Rule.Application.Tag.Pin {
        var json: JSON {
            .object(
                [("name", .string(name)), ("sha", .string(sha)), ("role", .string(role.rawValue))]
                    + (version.map { [("version", .string($0.description))] } ?? [])
            )
        }
    }
#endif
