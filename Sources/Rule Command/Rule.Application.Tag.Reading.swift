#if Command
    import Rule
    import Rule_Composition

    extension Rule.Application.Tag {
        struct Reading: Swift.Sendable {
            var snapshot: [Pin]
            var members: [Rule::Rule.Composition.Member]
            var takes: [Swift.String: Swift.Set<Swift.String>]
            var reasons: [Swift.String: [Swift.String]]
        }
    }
#endif
