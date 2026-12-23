#if Command
    import JSON
    import Rule

    extension Rule.Application.Tag {
        struct Pin: Swift.Sendable, Swift.Equatable {
            var name: Swift.String
            var sha: Swift.String
            var role: Role

            init(name: Swift.String, sha: Swift.String, role: Role = .row) {
                self.name = name
                self.sha = sha
                self.role = role
            }
        }
    }

    extension Rule.Application.Tag.Pin {
        var json: JSON {
            .object([("name", .string(name)), ("sha", .string(sha)), ("role", .string(role.rawValue))])
        }
    }
#endif
