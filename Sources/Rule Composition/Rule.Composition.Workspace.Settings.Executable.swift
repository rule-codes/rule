#if Command
    internal import JSON
    internal import JSON_Macros
    internal import Rule

    extension Rule.Composition.Workspace.Settings {
        @Coded
        struct Executable: Swift.Sendable, Swift.Equatable {
            let package: Swift.String
            let name: Swift.String
        }
    }
#endif
