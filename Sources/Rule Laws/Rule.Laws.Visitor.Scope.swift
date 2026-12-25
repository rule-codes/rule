#if Command
    internal import Rule

    extension Rule.Laws.Visitor {
        struct Scope {
            let text: Swift.String
            let path: [Swift.String]
            let references: [Rule.Laws.Reference]
            let isPublic: Swift.Bool
            let isHidden: Swift.Bool
        }
    }
#endif
