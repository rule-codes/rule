#if Command
    internal import JSON
    internal import JSON_Macros
    internal import Rule

    extension Rule.Composition.Workspace.Settings {
        @Coded
        struct Host: Swift.Sendable, Swift.Equatable {
            let project: Swift.String
            let name: Swift.String
        }
    }
#endif
