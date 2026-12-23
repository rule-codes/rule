#if Command
    import Rule

    extension Rule.Application.Tag.Swept {
        struct Check: Swift.Sendable, Swift.Equatable {
            var head: Swift.String
            var state: Swift.String
            var detail: Swift.String
        }
    }

    extension Rule.Application.Tag.Swept.Check {
        var passed: Swift.Bool { ["green", "excepted", "empty", "offplatform"].contains(state) }
    }
#endif
