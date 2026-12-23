#if Command
    internal import JSON
    internal import JSON_Macros
    internal import Rule

    extension Rule.Composition.Workspace.Settings {
        @Coded
        struct Document: Swift.Sendable, Swift.Equatable {
            let groups: [Rule::Rule.Composition.Workspace.Settings.Group]
            let omitted: [Rule::Rule.Composition.Workspace.Settings.Omission]
            let hosts: [Rule::Rule.Composition.Workspace.Settings.Host]
            let executables: [Rule::Rule.Composition.Workspace.Settings.Executable]
            let uncompiled: [Rule::Rule.Composition.Workspace.Settings.Uncompiled]
            let run: Swift.String
        }
    }
#endif
