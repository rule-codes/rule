#if Command
    internal import JSON
    internal import JSON_Macros
    internal import Rule

    extension Rule.Composition.Workspace.Settings {
        @Coded
        struct Group: Swift.Sendable, Swift.Equatable {
            let name: Swift.String
            let folders: [Swift.String]
            let isBeside: Swift.Bool
            let members: [Swift.String]
            let isLinked: Swift.Bool
        }
    }
#endif
