#if Command
    extension Rule.Source.Execution {
        package enum Error: Swift.Error, Sendable, Equatable {
            case duplicate(Rule::Rule.Source.Engine.ID)
        }
    }
#endif
