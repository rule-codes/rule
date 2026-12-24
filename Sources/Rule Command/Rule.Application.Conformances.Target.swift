#if Command
    import Command
    import Console
    import File_System
    import JSON
    import Process
    import Rule
    import Rule_Conformance
    import Rule_Counted

    extension Rule.Application.Conformances {
        struct Target {
            let library: Rule::Rule.Counted.Manifest.Library
            let reading: Rule::Rule.Conformance.Reading
            let files: [Swift.String]
        }
    }

    extension Rule.Application.Conformances.Target {
        var module: Swift.String { Rule::Rule.Module.name(of: library.target) }
    }
#endif
