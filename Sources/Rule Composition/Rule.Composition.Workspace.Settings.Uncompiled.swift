#if Command
    internal import JSON
    internal import JSON_Macros
    internal import Rule

    extension Rule.Composition.Workspace.Settings {
        @Coded
        struct Uncompiled: Swift.Sendable, Swift.Equatable {
            let package: Swift.String
            let target: Swift.String
            let trait: Swift.String
        }
    }
#endif
