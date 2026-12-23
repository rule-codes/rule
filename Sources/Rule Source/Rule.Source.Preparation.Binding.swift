#if Command
    package import JSON
    package import Rule
    package import Source_Repair

    extension Rule.Source.Preparation {
        package enum Binding: Sendable, Equatable {
            case package(Rule::Rule.Source.Subject.Binding)
        }
    }

    extension Rule.Source.Preparation.Binding: JSON.Coded {
        package static var coder: Coder { Coder() }
    }
#endif
