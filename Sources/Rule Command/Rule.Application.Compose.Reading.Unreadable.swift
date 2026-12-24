#if Command
    import Rule
    import Rule_Composition

    extension Rule.Application.Compose.Reading {
        struct Unreadable {
            var member: Rule::Rule.Composition.Member
            var detail: Swift.String
        }
    }
#endif
