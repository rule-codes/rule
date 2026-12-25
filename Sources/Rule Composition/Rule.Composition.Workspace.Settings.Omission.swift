#if Command
    internal import Git
    internal import Git_JSON
    internal import JSON
    internal import JSON_Macros
    internal import Rule

    extension Rule.Composition.Workspace.Settings {
        @Coded
        struct Omission: Swift.Sendable, Swift.Equatable {
            let path: Git::Git.Path
            let why: Swift.String
        }
    }
#endif
