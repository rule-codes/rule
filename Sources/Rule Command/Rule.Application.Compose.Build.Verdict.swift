#if Command
    import File_System
    import Package_Manager
    import Package_Manager_Model
    import Process
    internal import Rule
    import Rule_Composition

    extension Rule.Application.Compose.Build {
        struct Verdict {
            var member: Package.Name
            var state: Rule::Rule.Composition.Result.State
            var detail: Swift.String
        }
    }
#endif
