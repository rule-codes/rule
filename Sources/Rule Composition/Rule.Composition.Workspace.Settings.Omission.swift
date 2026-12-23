#if Command
    internal import JSON
    internal import JSON_Macros
    internal import Rule

    extension Rule.Composition.Workspace.Settings {
        @Coded
        struct Omission: Swift.Sendable, Swift.Equatable {
            let path: Swift.String
            let why: Swift.String
        }
    }
#endif
